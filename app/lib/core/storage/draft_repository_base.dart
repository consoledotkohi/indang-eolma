/// 작성 중인 초안(임시 저장) 로컬 저장소의 공통 로직 — `drafts.json` 한 벌.
///
/// 메모 일괄 추가·영수증 검수 화면이 앱을 닫거나 뒤로 나가도 쓰던 내용을 잃지
/// 않도록, 화면이 고칠 때마다 이 저장소에 던진다. 초안은 보조 정보라서
/// 모임 목록(`PartyRepository`)과 같은 방식으로 쓰되, 읽거나 쓰다 실패해도
/// 화면을 막지 않는다.
///
/// 저장 수단만 플랫폼 파일이 채운다([readStored]·[writeStored]·[preserveBroken]):
/// 모바일은 `drafts.json` 파일, 웹은 `localStorage`의 `indang_eolma.drafts` 칸이다.
///
/// 저장 포맷은 `{"version": 1, "savedAt": ..., "drafts": { 모임id: { "memo": {...},
/// "scan": {...} } }}`이다. 한 모임에 메모 초안과 검수 초안이 따로 붙고, 각각
/// 독립적으로 저장·삭제된다(메모를 저장해도 검수 초안은 남는다).
library;

import 'dart:convert';

import '../models/json_utils.dart';
import '../models/memo_draft.dart';
import '../scan/scan_draft.dart';

/// 초안 저장소의 공통 로직.
abstract class DraftRepositoryBase {
  DraftRepositoryBase();

  /// 저장 포맷 버전.
  static const int schemaVersion = 1;

  /// 저장 수단이 있는지 — false면 메모리에만 둔다(메모리 모드).
  bool get persists;

  final Map<String, MemoDraft> _memoDrafts = <String, MemoDraft>{};
  final Map<String, ScanDraft> _scanDrafts = <String, ScanDraft>{};
  bool _isLoaded = false;
  bool _isInMemory = false;

  /// 파일 쓰기를 한 줄로 세우는 체인.
  ///
  /// 디바운스 저장과 화면 이탈 저장이 겹치면 같은 곳을 두 번 쓰게 되므로,
  /// 앞선 쓰기가 끝난 뒤에 다음 쓰기를 시작한다(마지막에 부른 값이 남는다).
  Future<void> _writeChain = Future<void>.value();

  /// 저장된 문서 원문을 읽는다. 없거나 읽을 수 없으면 null.
  Future<String?> readStored();

  /// 문서 원문을 저장한다. 저장에 성공했으면 true.
  Future<bool> writeStored(String raw);

  /// 읽지 못한 원문을 `.broken` 자리에 남겨 둔다(원본 보존).
  Future<void> preserveBroken();

  /// 한 번이라도 [load]를 마쳤는지.
  bool get isLoaded => _isLoaded;

  /// 마지막 저장이 메모리에만 머물렀는지(저장 실패·메모리 모드).
  bool get isInMemoryOnly => _isInMemory;

  /// 저장된 초안이 하나도 없는지.
  bool get isEmpty => _memoDrafts.isEmpty && _scanDrafts.isEmpty;

  /// 그 모임에 저장된 초안이 있는지('이어서 작성' 안내 판단).
  bool hasDraft(String partyId) =>
      _memoDrafts.containsKey(partyId) || _scanDrafts.containsKey(partyId);

  /// 모임의 메모 초안. 없으면 null.
  MemoDraft? memoDraft(String partyId) => _memoDrafts[partyId];

  /// 모임의 영수증 검수 초안. 없으면 null.
  ScanDraft? scanDraft(String partyId) => _scanDrafts[partyId];

  /// 저장소에서 읽는다. 저장이 없거나 깨졌으면 빈 상태로 시작한다.
  Future<void> load() async {
    if (_isLoaded) {
      return;
    }
    if (persists) {
      await _readFromStorage();
    } else {
      _isInMemory = true;
    }
    _isLoaded = true;
  }

  /// 메모 초안을 저장한다. 빈 초안이면 저장 대신 지운다.
  Future<void> saveMemoDraft(String partyId, MemoDraft draft) async {
    if (draft.isEmpty) {
      await clearMemoDraft(partyId);
      return;
    }
    _memoDrafts[partyId] = draft;
    await _flush();
  }

  /// 영수증 검수 초안을 저장한다.
  ///
  /// 화면이 넘긴 객체를 그대로 들고 있으면 이후 수정이 저장된 값까지 바꾸므로,
  /// 저장 포맷으로 한 번 옮겨 담아 그 순간의 상태를 따로 보관한다.
  Future<void> saveScanDraft(String partyId, ScanDraft draft) async {
    _scanDrafts[partyId] = ScanDraft.fromJson(draft.toJson()) ?? draft;
    await _flush();
  }

  /// 메모 초안만 지운다 — 그 모임의 검수 초안은 그대로 둔다.
  Future<void> clearMemoDraft(String partyId) async {
    if (_memoDrafts.remove(partyId) == null) {
      return;
    }
    await _flush();
  }

  /// 검수 초안만 지운다 — 그 모임의 메모 초안은 그대로 둔다.
  Future<void> clearScanDraft(String partyId) async {
    if (_scanDrafts.remove(partyId) == null) {
      return;
    }
    await _flush();
  }

  /// 모임 하나에 붙은 초안을 모두 지운다(모임을 지울 때).
  Future<void> clearParty(String partyId) async {
    final bool removedMemo = _memoDrafts.remove(partyId) != null;
    final bool removedScan = _scanDrafts.remove(partyId) != null;
    if (!removedMemo && !removedScan) {
      return;
    }
    await _flush();
  }

  /// 초안 전체를 지운다.
  Future<void> clearAll() async {
    if (_memoDrafts.isEmpty && _scanDrafts.isEmpty) {
      return;
    }
    _memoDrafts.clear();
    _scanDrafts.clear();
    await _flush();
  }

  // ── 저장 포맷 ─────────────────────────────────────────────────────

  /// 원문을 읽어 모임별 초안을 채운다.
  ///
  /// 원문 전체가 JSON이 아니면 `.broken`으로 남겨 두고 빈 상태로 시작하고,
  /// 항목 하나가 이상하면 그 항목만 건너뛴다(초안 때문에 앱이 막히지 않는다).
  Future<void> _readFromStorage() async {
    final String? raw = await readStored();
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      final Map<String, Object?> root = asJsonMap(decoded);
      final Map<String, Object?> drafts = asJsonMap(root['drafts']);
      for (final MapEntry<String, Object?> entry in drafts.entries) {
        final Map<String, Object?> row = asJsonMap(entry.value);
        final Map<String, Object?> memo = asJsonMap(row['memo']);
        if (memo.isNotEmpty) {
          final MemoDraft draft = MemoDraft.fromJson(memo);
          if (!draft.isEmpty) {
            _memoDrafts[entry.key] = draft;
          }
        }
        final Map<String, Object?> scan = asJsonMap(row['scan']);
        if (scan.isNotEmpty) {
          final ScanDraft? draft = ScanDraft.fromJson(scan);
          if (draft != null) {
            _scanDrafts[entry.key] = draft;
          }
        }
      }
    } on FormatException {
      await preserveBroken();
    }
  }

  /// 지금 상태를 저장한다. 메모리 모드면 아무 일도 하지 않는다.
  Future<void> _flush() async {
    if (!persists) {
      _isInMemory = true;
      return;
    }
    final String raw = _encode();
    _writeChain = _writeChain.then((_) async {
      _isInMemory = !await writeStored(raw);
    });
    await _writeChain;
  }

  /// 저장 포맷으로 직렬화한다.
  String _encode() {
    final Set<String> partyIds = <String>{
      ..._memoDrafts.keys,
      ..._scanDrafts.keys,
    };
    final Map<String, Object?> drafts = <String, Object?>{};
    for (final String partyId in partyIds) {
      final MemoDraft? memo = _memoDrafts[partyId];
      final ScanDraft? scan = _scanDrafts[partyId];
      drafts[partyId] = <String, Object?>{
        if (memo != null) 'memo': memo.toJson(),
        if (scan != null) 'scan': scan.toJson(),
      };
    }
    return '${const JsonEncoder.withIndent('  ').convert(<String, Object?>{'version': schemaVersion, 'savedAt': DateTime.now().toIso8601String(), 'drafts': drafts})}\n';
  }
}
