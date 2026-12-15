import 'dart:io';

import 'draft_repository_base.dart';

/// 모바일·데스크톱 초안 저장소 — `drafts.json` 파일 하나.
///
/// 모임 목록과 같은 방식(임시 파일 + rename)으로 쓰되, 읽거나 쓰다 실패해도
/// 화면을 막지 않는다. 웹 빌드에서는 이 파일을 컴파일하지 않는다
/// (`draft_repository.dart`의 조건부 import).
class DraftRepository extends DraftRepositoryBase {
  /// 파일 기반 저장소.
  DraftRepository({required this.file});

  /// 파일 없이 메모리에만 두는 저장소(테스트·미리보기).
  DraftRepository.memory() : file = null;

  /// 저장 파일 경로(메모리 모드면 null).
  final File? file;

  /// 저장 포맷 버전 — `parties.json`·`localStorage` 모두 같은 값을 쓴다.
  static const int schemaVersion = DraftRepositoryBase.schemaVersion;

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
