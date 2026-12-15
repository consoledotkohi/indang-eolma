import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'receipt_proxy_client.dart';

/// 웹 전송 계층 — 브라우저 `fetch`.
///
/// 프록시 워커는 CORS 헤더를 돌려주므로 브라우저에서도 같은 `/scan`을 부를 수 있다.
/// 웹 빌드에서만 컴파일된다(`receipt_proxy_client.dart`의 조건부 import).
ReceiptTransport defaultReceiptTransport() => const WebReceiptTransport();

/// `fetch` 기반 전송 — 타임아웃이 지나면 요청을 버리고 예외를 던진다.
class WebReceiptTransport implements ReceiptTransport {
  const WebReceiptTransport();

  @override
  Future<ReceiptProxyResponse> post({
    required Uri endpoint,
    required String body,
    required Map<String, String> headers,
    required Duration timeout,
  }) async {
    final web.Headers webHeaders = web.Headers();
    for (final MapEntry<String, String> header in headers.entries) {
      webHeaders.append(header.key, header.value);
    }
    final web.RequestInit init = web.RequestInit(
      method: 'POST',
      headers: webHeaders,
      body: body.toJS,
    );
    try {
      final web.Response response = await web.window
          .fetch(endpoint.toString().toJS, init)
          .toDart
          .timeout(timeout);
      final String text = (await response.text().toDart).toDart;
      return ReceiptProxyResponse(statusCode: response.status, body: text);
    } on TimeoutException {
      rethrow;
    } on Object catch (error) {
      // 네트워크 끊김·CORS 거부가 모두 여기로 온다(브라우저는 원인을 감춘다).
      throw ReceiptNetworkException(detail: error.toString());
    }
  }
}
