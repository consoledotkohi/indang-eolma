import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../core/utils/formatters.dart';

/// 정산 영수증 PNG를 앱 Documents 폴더에 저장하고 경로를 돌려준다.
///
/// 사진 앨범(네이티브 권한 필요) 대신 앱 폴더에 두고, 카톡 등 다른 앱에는 사용자가
/// 파일을 골라 붙이거나 [SettlementText]의 문구를 붙여 넣는다. 기기 밖으로 나가지 않는다.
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

/// 저장 파일 이름 — `정산영수증-칭다오-2박3일-여행-20261215.png`.
///
/// 파일 이름에 쓸 수 없는 문자는 하이픈으로 바꾼다(경로 구분자·공백·따옴표 등).
String receiptFileName({required String title, required DateTime date}) {
  final String safe = title
      .trim()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final String stamp =
      '${date.year}${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
  final String base = safe.isEmpty ? '모임' : safe;
  return '정산영수증-$base-$stamp.png';
}

/// 저장 결과 안내에 쓰는 짧은 이름(경로 전체는 너무 길다).
String shortFileName(String path) {
  final int index = path.lastIndexOf(Platform.pathSeparator);
  return index < 0 ? path : path.substring(index + 1);
}

/// `정산 영수증 저장` 스낵바 문구 — 저장한 날짜를 함께 적어 어느 파일인지 알린다.
String savedMessage(String path, DateTime date) =>
    '${shortFileName(path)} 저장 · ${formatDotDate(date)}';
