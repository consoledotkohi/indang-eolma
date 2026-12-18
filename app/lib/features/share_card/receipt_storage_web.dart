import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../core/toss/toss_bridge.dart';
import '../../platform/app_platform.dart';

/// 정산 영수증 PNG를 기기에 저장하고 파일 이름을 돌려준다.
///
/// - 토스 미니앱 빌드(`PLATFORM=toss`)에서는 앱인토스 `File.saveBase64` SDK로 저장한다 —
///   토스 앱 WebView(iOS)는 `blob:` URL 다운로드를 막아 `Error opening URL: blob:…`가 난다.
/// - 일반 웹 빌드(gh-pages 데모)나 토스 SDK를 못 쓰는 미리보기 환경에서는 지금처럼
///   브라우저 다운로드(`<a download>`)로 내려받는다. 서버로 보내지 않는다.
///
/// 파일 이름은 모바일과 같은 규칙([receiptFileName])을 쓴다. 웹 빌드에서만 컴파일된다
/// (`receipt_storage.dart`의 조건부 import).
Future<String> saveReceiptPng(
  Uint8List bytes, {
  required String fileName,
}) async {
  if (AppPlatform.fromEnvironment.isToss) {
    final TossImageSaveResult saved = await createTossBridge().saveImage(
      bytes: bytes,
      fileName: fileName,
      mimeType: 'image/png',
    );
    if (saved == TossImageSaveResult.saved) {
      return fileName;
    }
  }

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
