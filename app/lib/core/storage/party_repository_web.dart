import 'local_storage_document.dart';
import 'party_repository_base.dart';

/// 웹 저장소 — `localStorage`의 `indang_eolma.parties` 칸 하나.
///
/// 모바일 `parties.json`과 같은 JSON 포맷을 그대로 쓴다. 모바일의 임시 파일 +
/// rename 대신 `setItem` 한 번이라, 값이 반쯤 쓰인 채로 남지 않는다.
/// 웹 빌드에서만 컴파일된다(`party_repository.dart`의 조건부 import).
class PartyRepository extends PartyRepositoryBase {
  /// 브라우저 저장소. [seedSamples]가 true면 저장이 없을 때 샘플로 시작한다.
  /// 기본값은 false라 첫 실행은 빈 목록으로 시작한다(샘플은 설정에서 필요할 때 불러온다).
  PartyRepository({super.seedSamples = false})
    : document = const LocalStorageDocument('indang_eolma.parties');

  /// 저장 없이 메모리에만 두는 저장소(미리보기).
  PartyRepository.memory({super.seedSamples = false}) : document = null;

  /// 저장 칸(메모리 모드면 null).
  final LocalStorageDocument? document;

  /// 저장 포맷 버전 — `parties.json`·`localStorage` 모두 같은 값을 쓴다.
  static const int schemaVersion = PartyRepositoryBase.schemaVersion;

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
