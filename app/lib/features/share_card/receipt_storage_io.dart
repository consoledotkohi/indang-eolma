import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// 정산 영수증 PNG를 앱 Documents 폴더에 저장하고 경로를 돌려준다.
///
/// 기기 밖으로 나가지 않는다. 웹 빌드에서는 이 파일을 컴파일하지 않는다
/// (`receipt_storage.dart`의 조건부 import).
Future<String> saveReceiptPng(
  Uint8List bytes, {
  required String fileName,
}) async {
  final Directory documents = await getApplicationDocumentsDirectory();
  final Directory directory = Directory('${documents.path}/indang_eolma');
  await directory.create(recursive: true);
  final File file = File('${directory.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
