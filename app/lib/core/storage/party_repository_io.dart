import 'dart:io';

import 'party_repository_base.dart';

/// 모바일·데스크톱 저장소 — `parties.json` 파일 하나.
///
/// 쓰기는 임시 파일에 먼저 쓰고 rename해서, 저장 도중 앱이 죽어도 기존 파일이 반쯤
/// 잘려 남지 않는다. 파일 경로는 [PartyRepository.file]로 주입한다.
/// 웹 빌드에서는 이 파일을 컴파일하지 않는다(`party_repository.dart`의 조건부 import).
class PartyRepository extends PartyRepositoryBase {
  /// 파일 기반 저장소. [seedSamples]가 true면 파일이 없거나 비었을 때 샘플로 시작한다.
  /// 기본값은 false라 첫 실행은 빈 목록으로 시작한다(샘플은 설정에서 필요할 때 불러온다).
  PartyRepository({required this.file, super.seedSamples = false});

  /// 파일 없이 메모리에만 두는 저장소(테스트·미리보기).
  PartyRepository.memory({super.seedSamples = false}) : file = null;

  /// 저장 파일 경로(메모리 모드면 null).
  final File? file;

  /// 저장 포맷 버전 — `parties.json`·`localStorage` 모두 같은 값을 쓴다.
  static const int schemaVersion = PartyRepositoryBase.schemaVersion;

  @override
  bool get persists => file != null;

  @override
  Future<String?> readStored() async {
    final File? file = this.file;
    if (file == null) {
      return null;
    }
    try {
      if (!await file.exists()) {
        return null;
      }
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<bool> writeStored(String raw) async {
    final File? file = this.file;
    if (file == null) {
      return false;
    }
    try {
      final Directory parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      final File temp = File('${file.path}.tmp');
      await temp.writeAsString(raw, flush: true);
      await temp.rename(file.path);
    } on FileSystemException {
      // 저장 실패는 화면을 막지 않는다. 다음 저장에서 다시 시도한다.
      return false;
    }
    return true;
  }

  @override
  Future<void> preserveBroken() async {
    final File? file = this.file;
    if (file == null) {
      return;
    }
    try {
      await file.copy('${file.path}.broken');
    } on FileSystemException {
      // 백업까지 실패하면 원본을 그대로 두고 진행한다.
    }
  }
}
