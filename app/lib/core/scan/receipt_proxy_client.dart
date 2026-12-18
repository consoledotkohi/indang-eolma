/// 영수증 스캔용 HTTPS 클라이언트 — 앱은 Gemini 키를 갖지 않고 프록시만 부른다.
///
/// 흐름: 사진 바이트 → [stripJpegExif]로 위치·기기 메타데이터 제거 → base64 JSON →
/// `POST {baseUrl}/scan` → 정규화된 [ReceiptScanResult].
///
/// 프록시 주소가 없으면(개발·시안 확인) [ScanPresets.demoReceipt]를 돌려준다.
/// 네트워크 호출은 [ReceiptTransport]로 분리해 두어 테스트에서 갈아끼울 수 있고,
/// 실제 전송은 모바일 `dart:io`(`receipt_transport_io.dart`)와 브라우저 `fetch`
/// (`receipt_transport_web.dart`)로 나눠 조건부 import로 고른다.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'jpeg_exif.dart';
import 'receipt_scan_result.dart';
import 'receipt_transport_io.dart'
    if (dart.library.js_interop) 'receipt_transport_web.dart'
    as transport_impl;
import 'scan_presets.dart';

/// 프록시 호출 실패 — 화면은 이 예외의 [message]를 그대로 안내에 쓴다.
class ReceiptProxyException implements Exception {
  const ReceiptProxyException(this.message, {this.statusCode, this.rateLimit});

  /// 사용자에게 보여 줄 짧은 안내.
  final String message;

  /// HTTP 상태 코드(응답을 받은 경우).
  final int? statusCode;

  /// 프록시가 함께 알려 준 오늘 남은 스캔 횟수(429·성공 모두). 없으면 null.
  final ReceiptRateLimit? rateLimit;

  @override
  String toString() => 'ReceiptProxyException($statusCode): $message';
}

/// 전송 계층이 네트워크 때문에 실패했다는 표시.
///
/// `dart:io`의 `SocketException`·브라우저의 `fetch` 거부는 플랫폼마다 타입이 달라서,
/// 전송 계층이 이 예외로 한 번 감싸고 안내 문구는 [ReceiptProxyClient]가 고른다.
class ReceiptNetworkException implements Exception {
  const ReceiptNetworkException({
    this.kind = ReceiptNetworkFailure.unreachable,
    this.detail = '',
  });

  /// 실패 종류 — 안내 문구를 가른다.
  final ReceiptNetworkFailure kind;

  /// 원인 문자열(디버깅용, 화면에는 쓰지 않는다).
  final String detail;

  @override
  String toString() => 'ReceiptNetworkException(${kind.name}): $detail';
}

/// 네트워크 실패 종류.
enum ReceiptNetworkFailure {
  /// 연결 자체가 안 됨(오프라인·DNS·CORS 등).
  unreachable,

  /// 연결은 됐지만 서버가 응답을 끝내지 못함.
  server,
}

/// 프록시가 돌려준 원문 응답.
class ReceiptProxyResponse {
  const ReceiptProxyResponse({required this.statusCode, required this.body});

  /// HTTP 상태 코드.
  final int statusCode;

  /// 응답 본문(UTF-8 디코딩된 JSON 문자열).
  final String body;
}

/// 전송 계층 — 실제 구현은 플랫폼 파일(`receipt_transport_io.dart`·`_web.dart`),
/// 테스트는 가짜 구현을 쓴다.
abstract interface class ReceiptTransport {
  /// [endpoint]로 JSON 본문을 POST하고 응답 본문을 돌려준다.
  ///
  /// 시간이 지나면 `TimeoutException`, 연결이 안 되면 [ReceiptNetworkException]을 던진다.
  Future<ReceiptProxyResponse> post({
    required Uri endpoint,
    required String body,
    required Map<String, String> headers,
    required Duration timeout,
  });
}

/// 영수증 파싱 프록시 클라이언트.
class ReceiptProxyClient {
  ReceiptProxyClient({
    String baseUrl = '',
    this.demoMode = false,
    // 모바일 네트워크 지연과 워커의 폴백 모델 재시도(최대 3모델)를 함께 덮는다.
    this.timeout = const Duration(seconds: 35),
    this.appToken,
    ReceiptTransport? transport,
  }) : baseUrl = baseUrl.trim(),
       _transport = transport ?? transport_impl.defaultReceiptTransport();

  /// 빌드 시 `--dart-define=RECEIPT_PROXY_URL=https://…`로 주소를 넣는다.
  /// 비워 두면 데모 프리셋으로 동작한다(키·서버 없이 화면 확인).
  factory ReceiptProxyClient.fromEnvironment() {
    return ReceiptProxyClient(
      baseUrl: const String.fromEnvironment('RECEIPT_PROXY_URL'),
      appToken: const String.fromEnvironment('RECEIPT_APP_TOKEN').isEmpty
          ? null
          : const String.fromEnvironment('RECEIPT_APP_TOKEN'),
    );
  }

  /// 프록시 루트 주소(`https://indang-eolma-proxy.example.workers.dev`).
  final String baseUrl;

  /// 데모 모드 — 서버가 있어도 프리셋만 쓴다(시안 캡처·오프라인 확인).
  final bool demoMode;

  /// 요청 하나의 최대 대기 시간(기본 35초).
  final Duration timeout;

  /// 프록시에 함께 보내는 앱 토큰(워커에 `APP_TOKEN`을 넣었을 때). 없으면 생략.
  final String? appToken;

  final ReceiptTransport _transport;

  /// 앱이 프록시로 보낼 수 있는 최대 사진(바이트). 워커 본문 상한(5MB) 안에 넉넉히 든다.
  static const int maxPayloadBytes = 3 * 1024 * 1024;

  /// 실제 프록시로 호출할 수 있는 상태인지. 아니면 [scan]이 데모 프리셋을 준다.
  bool get isConfigured => !demoMode && baseUrl.isNotEmpty;

  /// 스캔 엔드포인트.
  Uri get scanEndpoint => Uri.parse(
    '${baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl}/scan',
  );

  /// 영수증 사진을 보내 품목을 받는다.
  ///
  /// [jpegBytes]는 EXIF가 남아 있어도 된다 — 보내기 전에 [stripJpegExif]로 지운다
  /// (JPEG가 아니면 그대로 보낸다). [mimeType]은 실제 바이트의 형식이며, 프록시가
  /// 받지 않는 값이면 `image/jpeg`로 물러난다.
  /// [currencyHint]는 영수증에 통화 표시가 흐릴 때 쓰는 힌트(모임 기본 통화).
  Future<ReceiptScanResult> scan({
    required Uint8List jpegBytes,
    String mimeType = 'image/jpeg',
    String? currencyHint,
  }) async {
    if (!isConfigured) {
      return ScanPresets.demoReceipt();
    }

    final Uint8List stripped = stripJpegExif(jpegBytes);
    final String encoded = base64Encode(stripped);
    if (stripped.length > maxPayloadBytes) {
      throw const ReceiptProxyException('영수증 사진이 너무 커요. 다시 찍어 주세요');
    }

    final Map<String, Object?> payload = <String, Object?>{
      'image': encoded,
      'mimeType': _allowedMimeType(mimeType),
      if (currencyHint != null && currencyHint.isNotEmpty)
        'currencyHint': currencyHint,
    };

    final ReceiptProxyResponse response;
    try {
      response = await _transport.post(
        endpoint: scanEndpoint,
        body: jsonEncode(payload),
        headers: <String, String>{
          'accept': 'application/json',
          if (appToken != null && appToken!.isNotEmpty)
            'x-app-token': appToken!,
        },
        timeout: timeout,
      );
    } on TimeoutException {
      throw const ReceiptProxyException('영수증 인식이 응답하지 않아요. 잠시 뒤 다시 시도해 주세요');
    } on ReceiptNetworkException catch (error) {
      throw ReceiptProxyException(switch (error.kind) {
        ReceiptNetworkFailure.unreachable => '네트워크에 연결할 수 없어요',
        ReceiptNetworkFailure.server => '영수증 인식 서버에 연결하지 못했어요',
      });
    }

    return parseResponse(response, fallbackCurrency: currencyHint ?? 'KRW');
  }

  /// 프록시 응답을 [ReceiptScanResult]로 바꾼다. 실패 응답은 예외로 돌린다.
  ///
  /// 워커는 `{ ok: true, storeName, currency, items, totalAmount }`를 돌려주고,
  /// 실패는 `{ ok: false, error, message }` + 4xx/5xx다.
  ReceiptScanResult parseResponse(
    ReceiptProxyResponse response, {
    String fallbackCurrency = 'KRW',
  }) {
    Map<String, Object?>? decoded;
    try {
      final Object? json = jsonDecode(response.body);
      if (json is Map<String, Object?>) {
        decoded = json;
      } else if (json is Map<Object?, Object?>) {
        decoded = <String, Object?>{
          for (final MapEntry<Object?, Object?> entry in json.entries)
            if (entry.key is String) entry.key! as String: entry.value,
        };
      }
    } on FormatException {
      decoded = null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final Object? message = decoded?['message'];
      throw ReceiptProxyException(
        message is String && message.isNotEmpty
            ? message
            : statusMessage(response.statusCode),
        statusCode: response.statusCode,
        rateLimit: ReceiptRateLimit.tryParse(decoded?['rateLimit']),
      );
    }
    if (decoded == null) {
      throw const ReceiptProxyException('영수증 인식 결과를 읽지 못했어요');
    }
    if (decoded['ok'] == false) {
      final Object? message = decoded['message'];
      throw ReceiptProxyException(
        message is String && message.isNotEmpty ? message : '영수증을 읽지 못했어요',
        statusCode: response.statusCode,
      );
    }

    final Object? nested = decoded['receipt'];
    final Map<String, Object?> receipt = nested is Map<Object?, Object?>
        ? <String, Object?>{
            for (final MapEntry<Object?, Object?> entry in nested.entries)
              if (entry.key is String) entry.key! as String: entry.value,
          }
        : decoded;
    // 한도는 응답 최상위에 실려 온다 — `receipt`로 한 겹 감싸 온 응답도 읽게 옮긴다.
    if (!receipt.containsKey('rateLimit') && decoded['rateLimit'] != null) {
      receipt['rateLimit'] = decoded['rateLimit'];
    }

    final ReceiptScanResult result = ReceiptScanResult.fromJson(
      receipt,
      fallbackCurrency: fallbackCurrency,
    );
    if (result.items.isEmpty) {
      throw const ReceiptProxyException('영수증에서 품목을 찾지 못했어요. 다시 스캔해 주세요');
    }
    return result;
  }

  /// 프록시가 받는 형식으로 맞춘다 — 모르는 값은 `image/jpeg`로 둔다.
  ///
  /// 워커의 `ALLOWED_MIME`과 같은 목록이다.
  static String _allowedMimeType(String mimeType) {
    final String value = mimeType.split(';').first.trim().toLowerCase();
    const Set<String> allowed = <String>{
      'image/jpeg',
      'image/png',
      'image/webp',
    };
    if (value == 'image/jpg') {
      return 'image/jpeg';
    }
    return allowed.contains(value) ? value : 'image/jpeg';
  }

  /// 상태 코드별 기본 안내 문구.
  static String statusMessage(int statusCode) {
    return switch (statusCode) {
      400 => '영수증 사진을 읽을 수 없어요. 다시 찍어 주세요',
      401 || 403 => '영수증 인식 권한이 없어요',
      413 => '영수증 사진이 너무 커요. 다시 찍어 주세요',
      429 => '오늘 영수증 스캔 횟수를 다 썼어요. 내일 다시 시도해 주세요',
      502 => '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
      _ => '영수증 인식에 실패했어요 ($statusCode)',
    };
  }
}
