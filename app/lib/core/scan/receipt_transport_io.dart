import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'receipt_proxy_client.dart';

/// 모바일·데스크톱 전송 계층 — `dart:io` HttpClient.
///
/// 웹 빌드에서는 이 파일을 컴파일하지 않는다
/// (`receipt_proxy_client.dart`의 조건부 import).
ReceiptTransport defaultReceiptTransport() => const IoReceiptTransport();

/// `dart:io` HttpClient 기반 전송 — 타임아웃이 지나면 연결을 끊고 예외를 던진다.
class IoReceiptTransport implements ReceiptTransport {
  const IoReceiptTransport();

  @override
  Future<ReceiptProxyResponse> post({
    required Uri endpoint,
    required String body,
    required Map<String, String> headers,
    required Duration timeout,
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest request = await client
          .postUrl(endpoint)
          .timeout(timeout);
      request.headers.contentType = ContentType.json;
      for (final MapEntry<String, String> header in headers.entries) {
        request.headers.set(header.key, header.value);
      }
      final List<int> bytes = utf8.encode(body);
      request.contentLength = bytes.length;
      request.add(bytes);
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String text = await utf8.decoder
          .bind(response)
          .join()
          .timeout(timeout);
      return ReceiptProxyResponse(statusCode: response.statusCode, body: text);
    } on SocketException catch (error) {
      throw ReceiptNetworkException(detail: error.message);
    } on HttpException catch (error) {
      throw ReceiptNetworkException(
        kind: ReceiptNetworkFailure.server,
        detail: error.message,
      );
    } finally {
      client.close(force: true);
    }
  }
}
