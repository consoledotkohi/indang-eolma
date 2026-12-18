import 'dart:convert';

import '../models/models.dart';
import 'sample_parties.dart';

/// 모임 목록 로컬 저장소의 공통 로직 — 목록을 들고 있다가 바뀔 때마다 한 번에 저장한다.
///
/// - 정산 데이터는 기기 밖으로 나가지 않는다(오프라인 우선). 그래서 원격 DB 대신
///   기기 안 저장소 하나를 쓴다: 모바일·데스크톱은 앱 Documents 폴더의 `parties.json`,
///   웹은 `localStorage`의 `indang_eolma.parties` 칸이다. 저장 수단만 플랫폼 파일이
///   채우고([readStored]·[writeStored]·[preserveBroken]), 목록을 다루는 규칙은 여기
///   한 곳에만 둔다.
/// - 저장 포맷은 `{"version": 1, "savedAt": ..., "parties": [...]}`이고, 각 모임은
///   [Party.toJson] 모양 그대로다. 읽을 때 [Party.fromJson]이 방어적으로 파싱하므로
///   앱 버전이 올라가며 필드가 늘어도 예전 저장을 그대로 연다.
/// - 모바일은 임시 파일에 먼저 쓰고 rename해서, 저장 도중 앱이 죽어도 기존 내용이
///   반쯤 잘려 남지 않는다(`party_repository_io.dart`).
/// - 저장 수단이 없는 메모리 모드(테스트·미리보기)는 `PartyRepository.memory()`다.
///
/// `party_repository.dart`가 조건부 import로 플랫폼 구현을 고르므로, 화면 코드는
/// `PartyRepository`라는 이름만 알면 된다.
abstract class PartyRepositoryBase {
  PartyRepositoryBase({required this.seedSamples});

  /// 저장 포맷 버전.
  static const int schemaVersion = 1;

  /// 저장된 것이 없을 때 샘플 모임으로 시작할지. 기본값은 false(빈 목록으로 시작).
  final bool seedSamples;

  /// 저장 수단이 있는지 — false면 메모리에만 둔다(메모리 모드).
  bool get persists;

  List<Party> _parties = const <Party>[];
  bool _isLoaded = false;
  bool _isInMemory = false;

  /// 저장된 문서 원문을 읽는다. 없거나 읽을 수 없으면 null.
  Future<String?> readStored();

  /// 문서 원문을 저장한다. 저장에 성공했으면 true.
  Future<bool> writeStored(String raw);

  /// 읽지 못한 원문을 `.broken` 자리에 남겨 둔다(원본 보존).
  Future<void> preserveBroken();

  /// 한 번이라도 [load]를 마쳤는지.
  bool get isLoaded => _isLoaded;

  /// 저장된 모임이 하나도 없는지(진단용).
  bool get isEmpty => _parties.isEmpty;

  /// 모임 목록 — 저장된 순서 그대로.
  List<Party> get parties => List<Party>.unmodifiable(_parties);

  /// 진행 중 모임(정산 전).
  List<Party> get inProgress => <Party>[
    for (final Party party in _parties)
      if (!party.isSettled) party,
  ];

  /// 정산을 마친 모임.
  List<Party> get settled => <Party>[
    for (final Party party in _parties)
      if (party.isSettled) party,
  ];

  /// 마지막 저장이 메모리에만 머물렀는지(저장 실패·메모리 모드).
  bool get isInMemoryOnly => _isInMemory;

  /// id로 모임을 찾는다. 없으면 null.
  Party? findById(String id) {
    for (final Party party in _parties) {
      if (party.id == id) {
        return party;
      }
    }
    return null;
  }

  /// 저장소에서 읽는다. 저장이 없거나 깨졌으면 [seedSamples]에 따라 샘플 또는 빈 목록으로 시작한다.
  Future<void> load() async {
    if (_isLoaded) {
      return;
    }
    final List<Party>? stored = persists ? await _readFromStorage() : null;
    if (stored != null) {
      _parties = stored;
    } else {
      _parties = seedSamples ? SampleParties.build() : const <Party>[];
      await _persist();
    }
    _isLoaded = true;
  }

  /// 모임 1건을 저장한다(같은 id면 교체, 없으면 추가).
  Future<void> upsert(Party party) async {
    _parties = <Party>[
      for (final Party item in _parties)
        if (item.id != party.id) item,
      party,
    ];
    await _persist();
  }

  /// 모임 1건을 지운다. 없는 id면 아무 일도 하지 않는다.
  Future<void> delete(String id) async {
    final List<Party> next = <Party>[
      for (final Party item in _parties)
        if (item.id != id) item,
    ];
    if (next.length == _parties.length) {
      return;
    }
    _parties = next;
    await _persist();
  }

  /// 목록 전체를 교체한다(체험용 샘플 불러오기·백업 가져오기).
  Future<void> replaceAll(List<Party> parties) async {
    _parties = List<Party>.of(parties);
    await _persist();
  }

  /// 체험용 샘플 모임 1건으로 되돌린다(설정의 '체험용 샘플 데이터 불러오기').
  Future<void> resetToSamples() async {
    _parties = SampleParties.build();
    await _persist();
  }

  // ── 저장 포맷 ─────────────────────────────────────────────────────

  /// 저장 원문을 읽어 모임 목록으로 바꾼다. 없거나 JSON이 아니면 null.
  Future<List<Party>?> _readFromStorage() async {
    final String? raw = await readStored();
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      final Map<String, Object?> root = asJsonMap(decoded);
      final List<Map<String, Object?>> rows = asJsonMapList(root['parties']);
      return <Party>[
        for (final Map<String, Object?> row in rows) Party.fromJson(row),
      ];
    } on FormatException {
      // 저장이 깨졌으면 지우지 않고 `.broken`으로 남겨 둔 뒤 [seedSamples]에 따라 시작한다.
      await preserveBroken();
      return null;
    }
  }

  /// 현재 목록을 저장한다. 메모리 모드면 아무 일도 하지 않는다.
  Future<void> _persist() async {
    if (!persists) {
      _isInMemory = true;
      return;
    }
    _isInMemory = !await writeStored(_encode());
  }

  /// 저장 포맷으로 직렬화한다.
  String _encode() {
    return '${const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'version': schemaVersion,
      'savedAt': DateTime.now().toIso8601String(),
      'parties': <Map<String, Object?>>[for (final Party party in _parties) party.toJson()],
    })}\n';
  }
}
