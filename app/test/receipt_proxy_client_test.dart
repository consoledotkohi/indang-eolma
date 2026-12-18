import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/currency.dart';
import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';
import 'package:indang_eolma/core/scan/receipt_scan_result.dart';

import 'support/fake_transport.dart';
import 'support/jpeg_fixture.dart';

void main() {
  group('ReceiptProxyClient — 프록시 응답 파싱', () {
    test('기본 타임아웃은 35초다(폴백 모델 재시도시간 포함)', () async {
      final FakeTransport transport = FakeTransport(
        (FakeTransportCall call) async =>
            ReceiptProxyResponse(statusCode: 200, body: successBody()),
      );
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: transport,
      );
      expect(client.timeout, const Duration(seconds: 35));

      await client.scan(jpegBytes: buildTestJpeg());
      expect(transport.lastCall!.timeout, const Duration(seconds: 35));
    });

    test('정상 응답을 품목·합계·통화로 정규화한다', () async {
      final FakeTransport transport = FakeTransport(
        (FakeTransportCall call) async =>
            ReceiptProxyResponse(statusCode: 200, body: successBody()),
      );
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: transport,
      );

      final ReceiptScanResult result = await client.scan(
        jpegBytes: buildTestJpeg(),
        currencyHint: CurrencyCodes.cny,
      );

      expect(client.isConfigured, isTrue);
      expect(transport.calls, 1);
      expect(
        transport.lastCall!.endpoint.toString(),
        'https://proxy.example.workers.dev/scan',
      );
      expect(result.storeName, '훠궈');
      expect(result.currency, CurrencyCodes.cny);
      expect(result.itemCount, 3);
      expect(result.items[2].quantity, 2);
      expect(result.itemTotal, 100);
      expect(result.totalAmount, 100);
      expect(result.confidence, closeTo(0.82, 0.001));
      expect(result.isDemo, isFalse);
    });

    test('보내기 전에 EXIF를 지우고 앱 토큰 헤더를 붙인다', () async {
      final FakeTransport transport = FakeTransport(
        (FakeTransportCall call) async =>
            ReceiptProxyResponse(statusCode: 200, body: successBody()),
      );
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev/',
        appToken: 'app-token-123',
        transport: transport,
      );

      final Uint8List original = buildTestJpeg();
      expect(containsAscii(original, 'GPSLatitude'), isTrue);
      await client.scan(jpegBytes: original);

      final FakeTransportCall call = transport.lastCall!;
      final Uint8List sent = call.imageBytes;
      expect(containsAscii(sent, 'GPSLatitude'), isFalse);
      expect(containsAscii(sent, 'Exif'), isFalse);
      expect(sent.length, lessThan(original.length));
      expect(sent.sublist(0, 2), <int>[0xFF, 0xD8]);
      expect(call.headers['x-app-token'], 'app-token-123');
      expect(call.json['mimeType'], 'image/jpeg');
      // 끝의 `/`가 겹치지 않는다.
      expect(
        call.endpoint.toString(),
        'https://proxy.example.workers.dev/scan',
      );
    });

    test('receipt 아래에 한 겹 더 감싼 응답도 읽는다', () async {
      final FakeTransport transport = FakeTransport(
        (FakeTransportCall call) async => ReceiptProxyResponse(
          statusCode: 200,
          body: jsonEncode(<String, Object?>{
            'ok': true,
            'receipt': jsonDecode(successBody()),
          }),
        ),
      );
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: transport,
      );

      final ReceiptScanResult result = await client.scan(
        jpegBytes: buildTestJpeg(),
      );
      expect(result.items.length, 3);
    });

    test('통화가 비면 힌트 통화로 채운다', () {
      final ReceiptProxyClient client = ReceiptProxyClient(
        transport: FakeTransport(
          (FakeTransportCall call) async =>
              ReceiptProxyResponse(statusCode: 200, body: '{}'),
        ),
      );
      final ReceiptScanResult result = client.parseResponse(
        ReceiptProxyResponse(
          statusCode: 200,
          body: jsonEncode(<String, Object?>{
            'ok': true,
            'storeName': '이자카야',
            'currency': '엔',
            'items': <Map<String, Object?>>[
              <String, Object?>{'qty': '2', 'amount': '1,200', 'name': '사케'},
            ],
            'total': '2400',
          }),
        ),
        fallbackCurrency: CurrencyCodes.jpy,
      );
      expect(result.currency, CurrencyCodes.jpy);
      expect(result.items.single.quantity, 2);
      expect(result.items.single.unitAmount, 1200);
      expect(result.totalAmount, 2400);
    });

    test('품목이 비면 실패로 본다', () {
      final ReceiptProxyClient client = ReceiptProxyClient(
        transport: FakeTransport(
          (FakeTransportCall call) async =>
              ReceiptProxyResponse(statusCode: 200, body: '{}'),
        ),
      );
      expect(
        () => client.parseResponse(
          ReceiptProxyResponse(
            statusCode: 200,
            body: jsonEncode(<String, Object?>{
              'ok': true,
              'items': <Object?>[],
            }),
          ),
        ),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException error) => error.message,
            'message',
            contains('품목을 찾지 못했어요'),
          ),
        ),
      );
    });
  });

  group('ReceiptProxyClient — 사진 형식', () {
    FakeTransport transportWith() {
      return FakeTransport(
        (FakeTransportCall call) async =>
            ReceiptProxyResponse(statusCode: 200, body: successBody()),
      );
    }

    test('고른 사진의 형식을 그대로 보낸다', () async {
      final FakeTransport transport = transportWith();
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: transport,
      );

      await client.scan(jpegBytes: buildTestJpeg(), mimeType: 'image/png');
      expect(transport.lastCall!.json['mimeType'], 'image/png');
    });

    test('프록시가 받지 않는 형식(HEIC 등)은 JPEG로 물러난다', () async {
      final FakeTransport transport = transportWith();
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: transport,
      );

      await client.scan(jpegBytes: buildTestJpeg(), mimeType: 'image/heic');
      expect(transport.lastCall!.json['mimeType'], 'image/jpeg');

      await client.scan(jpegBytes: buildTestJpeg(), mimeType: 'IMAGE/JPG');
      expect(transport.lastCall!.json['mimeType'], 'image/jpeg');
    });
  });

  group('ReceiptProxyClient — 오류 처리', () {
    ReceiptProxyClient clientWith(int status, String body) {
      return ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: FakeTransport(
          (FakeTransportCall call) async =>
              ReceiptProxyResponse(statusCode: status, body: body),
        ),
      );
    }

    test('429는 하루 한도 안내로 바뀐다', () async {
      final ReceiptProxyClient client = clientWith(
        429,
        jsonEncode(<String, Object?>{'ok': false, 'error': 'rate_limited'}),
      );
      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>()
              .having((ReceiptProxyException e) => e.statusCode, 'status', 429)
              .having(
                (ReceiptProxyException e) => e.message,
                'message',
                contains('오늘 영수증 스캔 횟수를 다 썼어요'),
              ),
        ),
      );
    });

    test('413은 사진 크기 안내로 바뀐다', () async {
      final ReceiptProxyClient client = clientWith(413, '');
      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.message,
            'message',
            contains('사진이 너무 커요'),
          ),
        ),
      );
    });

    test('워커가 보낸 message를 그대로 쓴다', () async {
      final ReceiptProxyClient client = clientWith(
        502,
        jsonEncode(<String, Object?>{
          'ok': false,
          'error': 'gemini_failed',
          'message': '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
        }),
      );
      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.message,
            'message',
            '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
          ),
        ),
      );
    });

    test('JSON이 아닌 응답은 파싱 실패 안내가 된다', () {
      final ReceiptProxyClient client = clientWith(200, '<html>oops</html>');
      expect(
        () => client.parseResponse(
          const ReceiptProxyResponse(
            statusCode: 200,
            body: '<html>oops</html>',
          ),
        ),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.message,
            'message',
            '영수증 인식 결과를 읽지 못했어요',
          ),
        ),
      );
    });

    test('타임아웃은 다시 시도 안내가 된다', () async {
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: FakeTransport(
          (FakeTransportCall call) async => throw TimeoutException('too slow'),
        ),
      );
      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.message,
            'message',
            contains('응답하지 않아요'),
          ),
        ),
      );
    });

    test('연결 실패는 네트워크 안내가 된다', () async {
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: FakeTransport(
          (FakeTransportCall call) async =>
              throw const ReceiptNetworkException(detail: 'no route to host'),
        ),
      );
      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.message,
            'message',
            '네트워크에 연결할 수 없어요',
          ),
        ),
      );
    });

    test('서버가 응답을 끝내지 못하면 서버 안내가 된다', () async {
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: FakeTransport(
          (FakeTransportCall call) async => throw const ReceiptNetworkException(
            kind: ReceiptNetworkFailure.server,
            detail: 'connection closed before full header',
          ),
        ),
      );
      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.message,
            'message',
            '영수증 인식 서버에 연결하지 못했어요',
          ),
        ),
      );
    });
  });

  group('ReceiptProxyClient — 오늘 남은 스캔 횟수', () {
    test('성공 응답의 rateLimit을 결과에 담는다', () async {
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: jsonTransport(
          jsonEncode(<String, Object?>{
            ...jsonDecode(successBody()) as Map<String, Object?>,
            'rateLimit': <String, Object?>{
              'limit': 10,
              'remaining': 9,
              'resetSeconds': 43200,
            },
          }),
        ),
      );

      final ReceiptScanResult result = await client.scan(
        jpegBytes: buildTestJpeg(),
      );
      expect(
        result.rateLimit,
        const ReceiptRateLimit(limit: 10, remaining: 9, resetSeconds: 43200),
      );
    });

    test('한도 초과(429)도 남은 횟수를 예외에 담는다', () async {
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: jsonTransport(
          jsonEncode(<String, Object?>{
            'ok': false,
            'error': 'rate_limited',
            'message': '오늘 영수증 스캔 횟수를 다 썼어요. 내일 다시 시도해 주세요',
            'rateLimit': <String, Object?>{
              'limit': 10,
              'remaining': 0,
              'resetSeconds': 60,
            },
          }),
          statusCode: 429,
        ),
      );

      await expectLater(
        client.scan(jpegBytes: buildTestJpeg()),
        throwsA(
          isA<ReceiptProxyException>().having(
            (ReceiptProxyException e) => e.rateLimit,
            'rateLimit',
            const ReceiptRateLimit(limit: 10, remaining: 0, resetSeconds: 60),
          ),
        ),
      );
    });

    test('rateLimit이 없거나 깨졌으면 null로 둔다', () async {
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        transport: jsonTransport(
          jsonEncode(<String, Object?>{
            ...jsonDecode(successBody()) as Map<String, Object?>,
            'rateLimit': <String, Object?>{'limit': 0, 'remaining': 5},
          }),
        ),
      );

      final ReceiptScanResult result = await client.scan(
        jpegBytes: buildTestJpeg(),
      );
      expect(result.rateLimit, isNull);
    });
  });

  group('ReceiptProxyClient — 설정 없음(데모)', () {
    test('주소가 없으면 예시 프리셋을 돌려주고 네트워크를 타지 않는다', () async {
      final FakeTransport transport = FakeTransport(
        (FakeTransportCall call) async =>
            ReceiptProxyResponse(statusCode: 200, body: successBody()),
      );
      final ReceiptProxyClient client = ReceiptProxyClient(
        transport: transport,
      );

      final ReceiptScanResult result = await client.scan(
        jpegBytes: buildTestJpeg(),
      );

      expect(client.isConfigured, isFalse);
      expect(transport.calls, 0);
      expect(result.isDemo, isTrue);
      expect(result.storeName, '투썸플레이스');
      expect(result.itemTotal, 21000);
      expect(result.items[0].quantity, 2);
    });

    test('데모 모드면 주소가 있어도 프리셋을 쓴다', () async {
      final FakeTransport transport = FakeTransport(
        (FakeTransportCall call) async =>
            ReceiptProxyResponse(statusCode: 200, body: successBody()),
      );
      final ReceiptProxyClient client = ReceiptProxyClient(
        baseUrl: 'https://proxy.example.workers.dev',
        demoMode: true,
        transport: transport,
      );
      final ReceiptScanResult result = await client.scan(
        jpegBytes: buildTestJpeg(),
      );
      expect(result.isDemo, isTrue);
      expect(transport.calls, 0);
    });
  });
}
