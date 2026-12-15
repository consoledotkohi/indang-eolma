import 'dart:io';

import 'app_prefs.dart';
import 'storage_directory_io.dart';

/// 모바일·데스크톱 설정 저장소 — 앱 폴더의 `settings.json` 파일 하나.
Future<AppPrefs> createAppPrefs() async {
  final Directory directory = await resolveStorageDirectory();
  return FileAppPrefs(File('${directory.path}/settings.json'));
}

/// `settings.json`에 설정을 담는다.
///
/// 쓰기는 모임 목록과 같은 방식(임시 파일 + rename)으로, 저장 도중 앱이 죽어도
/// 설정 파일이 반쯤 잘려 남지 않는다. 웹 빌드에서는 이 파일을 컴파일하지 않는다
/// (`app_prefs.dart`의 조건부 import).
class FileAppPrefs extends JsonAppPrefs {
  FileAppPrefs(this.file);

  /// 설정 파일 경로.
  final File file;

  @override
  Future<String?> readStored() async {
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
  Future<void> writeStored(String raw) async {
    try {
      final Directory parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      final File temp = File('${file.path}.tmp');
      await temp.writeAsString(raw, flush: true);
      await temp.rename(file.path);
    } on FileSystemException {
      // 설정 저장 실패는 앱을 막지 않는다 — 다음 실행에 다시 안내될 뿐이다.
    }
  }
}
