import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// 정산 영수증 PNG를 브라우저 다운로드로 내려받고 파일 이름을 돌려준다.
///
/// 브라우저가 파일을 직접 저장하므로 서버로 보내지 않는다. 파일 이름은 모바일과 같은
/// 규칙([receiptFileName])을 쓴다. 웹 빌드에서만 컴파일된다
/// (`receipt_storage.dart`의 조건부 import).
Future<String> saveReceiptPng(
  Uint8List bytes, {
  required String fileName,
}) async {
  final web.Blob blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final String url = web.URL.createObjectURL(blob);
  final web.HTMLAnchorElement anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  // 내려받기가 시작된 뒤 URL을 회수한다 — 누르자마자 회수하면 사파리가 다운로드를
  // 취소하는 경우가 있다.
  unawaited(
    Future<void>.delayed(
      const Duration(seconds: 1),
      () => web.URL.revokeObjectURL(url),
    ),
  );
  return fileName;
}
