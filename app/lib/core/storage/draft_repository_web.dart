import 'draft_repository_base.dart';
import 'local_storage_document.dart';

/// 웹 초안 저장소 — `localStorage`의 `indang_eolma.drafts` 칸 하나.
///
/// 모바일 `drafts.json`과 같은 JSON 포맷을 그대로 쓴다. 웹 빌드에서만 컴파일된다
/// (`draft_repository.dart`의 조건부 import).
class DraftRepository extends DraftRepositoryBase {
  /// 브라우저 저장소.
  DraftRepository()
    : document = const LocalStorageDocument('indang_eolma.drafts');

  /// 저장 없이 메모리에만 두는 저장소.
  DraftRepository.memory() : document = null;

  /// 저장 칸(메모리 모드면 null).
  final LocalStorageDocument? document;

  /// 저장 포맷 버전 — `parties.json`·`localStorage` 모두 같은 값을 쓴다.
  static const int schemaVersion = DraftRepositoryBase.schemaVersion;

  @override
  bool get persists => document != null;

  @override
  Future<String?> readStored() async {
    return document?.read();
  }

  @override
  Future<bool> writeStored(String raw) async {
    return await document?.write(raw) ?? false;
  }

  @override
  Future<void> preserveBroken() async {
    await document?.preserveBroken();
  }
}
