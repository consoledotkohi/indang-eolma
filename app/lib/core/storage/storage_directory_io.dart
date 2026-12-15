import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 모임·초안·설정 JSON을 둘 폴더 — 앱 Documents 폴더 안 `indang_eolma/`.
///
/// 경로를 못 얻는 환경(플러그인이 없는 데스크톱 러너 등)에서는 임시 폴더로 물러난다.
/// 어느 쪽이든 기기 밖으로 나가지 않는다. 모바일·데스크톱 빌드에서만 컴파일된다.
Future<Directory> resolveStorageDirectory() async {
  try {
    final Directory documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}/indang_eolma');
  } on Exception {
    return Directory('${Directory.systemTemp.path}/indang_eolma');
  }
}
