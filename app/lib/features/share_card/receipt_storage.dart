/// 정산 영수증 PNG 저장 — 화면이 쓰는 입구.
///
/// 같은 `saveReceiptPng`를 모바일·데스크톱은 앱 Documents 폴더의 파일로
/// (`receipt_storage_io.dart`), 웹은 브라우저 다운로드로(`receipt_storage_web.dart`)
/// 구현한다. 웹 빌드에 `dart:io`가 섞이지 않도록 조건부 import로 한쪽만 컴파일한다.
///
/// 사진 앨범(네이티브 권한 필요) 대신 앱 폴더·다운로드 폴더에 두고, 카톡 등 다른 앱에는
/// 사용자가 파일을 골라 붙이거나 [SettlementText]의 문구를 붙여 넣는다.
library;

import '../../core/utils/formatters.dart';

export 'receipt_storage_io.dart'
    if (dart.library.js_interop) 'receipt_storage_web.dart'
    show saveReceiptPng;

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
///
/// 모바일은 `/`·`\`로 끝나는 경로에서 파일 이름만 남기고, 웹은 이미 파일 이름 하나다.
String shortFileName(String path) {
  final int index = path.lastIndexOf(RegExp(r'[\\/]'));
  return index < 0 ? path : path.substring(index + 1);
}

/// `정산 영수증 저장` 스낵바 문구 — 저장한 날짜를 함께 적어 어느 파일인지 알린다.
String savedMessage(String path, DateTime date) =>
    '${shortFileName(path)} 저장 · ${formatDotDate(date)}';
