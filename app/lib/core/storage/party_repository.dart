import 'dart:convert';
import 'dart:io';

import '../models/models.dart';
import 'sample_parties.dart';

/// 모임 목록 로컬 저장소 — `parties.json` 파일 하나.
///
/// - 정산 데이터는 기기 밖으로 나가지 않는다(오프라인 우선). 그래서 원격 DB 대신
///   앱 Documents 폴더의 JSON 파일을 쓴다. 파일 경로는 [PartyRepository.file]로 주입한다.
/// - 저장 포맷은 `{"version": 1, "savedAt": ..., "parties": [...]}`이고, 각 모임은
///   [Party.toJson] 모양 그대로다. 읽을 때 [Party.fromJson]이 방어적으로 파싱하므로
///   앱 버전이 올라가며 필드가 늘어도 예전 파일을 그대로 연다.
/// - 쓰기는 임시 파일에 먼저 쓰고 rename해서, 저장 도중 앱이 죽어도 기존 파일이
///   반쯤 잘려 남지 않는다.
/// - [PartyRepository.memory]는 파일 없이 메모리에만 두는 모드다(테스트·미리보기).
class PartyRepository {
  /// 파일 기반 저장소. [seedSamples]가 true면 파일이 없을 때 샘플 모임을 넣는다.
  PartyRepository({required this.file, this.seedSamples = true});

  /// 파일 없이 메모리에만 두는 저장소.
  PartyRepository.memory({this.seedSamples = false}) : file = null;

  /// 저장 포맷 버전.
  static const int schemaVersion = 1;

  /// 저장 파일 경로(메모리 모드면 null).
  final File? file;

  /// 파일이 없을 때 샘플 모임으로 시작할지.
  final bool seedSamples;
  List<Party> _parties = const <Party>[];
  bool _isLoaded = false;
  bool _isInMemory = false;

  /// 한 번이라도 [load]를 마쳤는지.
  bool get isLoaded => _isLoaded;

  /// 저장소가 비어 있지 않고 쓸 수 있는 상태인지(진단용).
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

  /// id로 모임을 찾는다. 없으면 null.
  Party? findById(String id) {
    for (final Party party in _parties) {
      if (party.id == id) {
        return party;
      }
    }
    return null;
  }

  /// 파일에서 읽는다. 파일이 없거나 깨졌으면 샘플로 시작한다.
  Future<void> load() async {
    if (_isLoaded) {
      return;
    }
    final List<Party>? stored = await _readFromDisk();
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
    final List<Party> next = <Party>[
      for (final Party item in _parties)
        if (item.id != party.id) item,
      party,
    ];
    _parties = next;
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

  /// 목록 전체를 교체한다(샘플 복원·백업 가져오기).
  Future<void> replaceAll(List<Party> parties) async {
    _parties = List<Party>.of(parties);
    await _persist();
  }

  /// 시안 확인용 샘플 모임 4건으로 되돌린다.
  Future<void> resetToSamples() async {
    _parties = SampleParties.build();
    await _persist();
  }

  // ── 파일 입출력 ───────────────────────────────────────────────────

  /// 파일을 읽는다. 파일이 없거나 읽을 수 없으면 null(호출부가 샘플로 대체).
  Future<List<Party>?> _readFromDisk() async {
    final File? file = this.file;
    if (file == null) {
      _isInMemory = true;
      return null;
    }
    try {
      if (!await file.exists()) {
        return null;
      }
      final String raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return null;
      }
      final Object? decoded = jsonDecode(raw);
      final Map<String, Object?> root = asJsonMap(decoded);
      final List<Map<String, Object?>> rows = asJsonMapList(root['parties']);
      return <Party>[
        for (final Map<String, Object?> row in rows) Party.fromJson(row),
      ];
    } on FormatException {
      // 저장 파일이 깨졌으면 지우지 않고 옆에 `.broken`으로 남겨 둔 뒤 샘플로 시작한다.
      await _preserveBrokenFile(file);
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _preserveBrokenFile(File file) async {
    try {
      await file.copy('${file.path}.broken');
    } on FileSystemException {
      // 백업까지 실패하면 원본을 그대로 두고 진행한다.
    }
  }

  /// 현재 목록을 파일에 쓴다. 메모리 모드면 아무 일도 하지 않는다.
  Future<void> _persist() async {
    final File? file = this.file;
    if (file == null) {
      _isInMemory = true;
      return;
    }
    try {
      final Directory parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      final String raw =
          '${const JsonEncoder.withIndent('  ').convert(<String, Object?>{
            'version': schemaVersion,
            'savedAt': DateTime.now().toIso8601String(),
            'parties': <Map<String, Object?>>[for (final Party party in _parties) party.toJson()],
          })}\n';
      final File temp = File('${file.path}.tmp');
      await temp.writeAsString(raw, flush: true);
      await temp.rename(file.path);
    } on FileSystemException {
      // 저장 실패는 화면을 막지 않는다. 다음 저장에서 다시 시도한다.
      _isInMemory = true;
      return;
    }
    _isInMemory = false;
  }

  /// 마지막 저장이 메모리에만 머물렀는지(파일 쓰기 실패 여부).
  bool get isInMemoryOnly => _isInMemory;
}
