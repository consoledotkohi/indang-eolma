import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';

/// 전송 계층 가짜 구현 — 실제 네트워크 없이 요청·응답을 그대로 들여다본다.
class FakeTransport implements ReceiptTransport {
  FakeTransport(this.respond);

  /// 요청을 받아 응답(또는 예외)을 돌려주는 함수.
  final Future<ReceiptProxyResponse> Function(FakeTransportCall call) respond;

  /// 마지막으로 보낸 요청.
  FakeTransportCall? lastCall;

  /// 보낸 요청 수.
  int calls = 0;

  @override
  Future<ReceiptProxyResponse> post({
    required Uri endpoint,
    required String body,
    required Map<String, String> headers,
    required Duration timeout,
  }) {
    calls += 1;
    final FakeTransportCall call = FakeTransportCall(
      endpoint: endpoint,
      body: body,
      headers: headers,
      timeout: timeout,
    );
    lastCall = call;
    return respond(call);
  }
}

/// 가짜 전송이 받은 요청 한 건.
class FakeTransportCall {
  const FakeTransportCall({
    required this.endpoint,
    required this.body,
    required this.headers,
    required this.timeout,
  });

  final Uri endpoint;
  final String body;
  final Map<String, String> headers;
  final Duration timeout;

  /// 본문 JSON.
  Map<String, Object?> get json => jsonDecode(body) as Map<String, Object?>;

  /// `image` 필드를 base64 디코딩한 바이트.
  Uint8List get imageBytes => base64Decode(json['image']! as String);
}

/// 항상 같은 JSON을 돌려주는 전송.
FakeTransport jsonTransport(String body, {int statusCode = 200}) {
  return FakeTransport(
    (FakeTransportCall call) async =>
        ReceiptProxyResponse(statusCode: statusCode, body: body),
  );
}

/// 성공 응답 본문 — 워커가 돌려주는 꼴 그대로.
String successBody({
  String storeName = '훠궈',
  String currency = 'CNY',
  double total = 100,
  List<Map<String, Object?>>? items,
}) {
  return jsonEncode(<String, Object?>{
    'ok': true,
    'storeName': storeName,
    'currency': currency,
    'items':
        items ??
        <Map<String, Object?>>[
          <String, Object?>{'name': '소고기 세트', 'quantity': 1, 'unitAmount': 58},
          <String, Object?>{'name': '채소 세트', 'quantity': 1, 'unitAmount': 22},
          <String, Object?>{
            'name': '음료 · 공깃밥',
            'quantity': 2,
            'unitAmount': 10,
          },
        ],
    'totalAmount': total,
    'confidence': 0.82,
  });
}
