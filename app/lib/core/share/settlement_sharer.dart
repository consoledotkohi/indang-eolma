import 'package:flutter/foundation.dart';
import 'package:kakao_flutter_sdk_share/kakao_flutter_sdk_share.dart';

import 'kakao_app_config.dart';
import 'settlement_share_content.dart';

/// 공유 시도 결과 — 화면은 이 값으로 안내 문구를 고른다.
enum ShareOutcome {
  /// 카톡 공유 창(또는 카톡)을 열었다.
  shared,

  /// 기기에 카카오톡이 없어 열 수 없다.
  notInstalled,

  /// 지금 플랫폼(데스크톱 브라우저 등)에서는 카톡 공유를 지원하지 않는다.
  unsupported,

  /// 초기화·전송이 실패했다.
  failed,
}

/// 정산 카드를 카톡으로 보내는 일 — 화면은 이 인터페이스에만 기댄다.
///
/// 위젯 테스트는 [ShareOutcome]만 돌려주는 가짜 구현을 넣어, 실제 카카오 SDK·네트워크
/// 없이 버튼·안내·fallback을 확인한다.
abstract interface class SettlementSharer {
  /// 카드 글을 카톡으로 보낸다. 예외를 던지지 않고 [ShareOutcome]으로 알린다.
  Future<ShareOutcome> share(SettlementShareContent content);
}

/// 카카오 SDK 초기화 성공 여부 — 한 번만 초기화한다.
bool _kakaoReady = false;

/// 카카오 SDK를 초기화했는지(테스트에서 상태를 확인할 때).
bool get isKakaoSdkReady => _kakaoReady;

/// 카카오 SDK 초기화 — `KakaoSdk.init(nativeAppKey:, javaScriptAppKey:)`.
///
/// 네이티브(Android/iOS)는 네이티브 앱 키, 웹은 JavaScript 키를 SDK가 골라 쓴다
/// (`kIsWeb ? _jsKey : _nativeKey`). 초기화가 실패해도 앱은 계속 떠야 하므로 예외를
/// 삼키고 `false`를 돌려준다 — 그때 공유 버튼은 fallback 안내로 넘어간다.
Future<bool> ensureKakaoSdkReady() async {
  if (_kakaoReady) {
    return true;
  }
  try {
    await KakaoSdk.init(
      nativeAppKey: KakaoAppConfig.nativeAppKey,
      javaScriptAppKey: KakaoAppConfig.javaScriptAppKey,
      loggingEnabled: kDebugMode,
    );
    _kakaoReady = true;
  } on Object {
    _kakaoReady = false;
  }
  return _kakaoReady;
}

/// 테스트가 초기화 상태를 되돌릴 때 쓴다.
@visibleForTesting
void resetKakaoSdkReadyForTest() {
  _kakaoReady = false;
}

/// 실제 카카오톡 공유 — `ShareClient.shareDefault(FeedTemplate)`.
class KakaoSettlementSharer implements SettlementSharer {
  const KakaoSettlementSharer();

  @override
  Future<ShareOutcome> share(SettlementShareContent content) async {
    if (!await ensureKakaoSdkReady()) {
      return ShareOutcome.failed;
    }
    try {
      final bool available = await ShareClient.instance
          .isKakaoTalkSharingAvailable();
      if (!available) {
        // 웹에서 false면 카톡을 못 여는 브라우저(데스크톱)라는 뜻이고,
        // 네이티브에서 false면 기기에 카카오톡이 없다는 뜻이다.
        return kIsWeb ? ShareOutcome.unsupported : ShareOutcome.notInstalled;
      }
      await ShareClient.instance.shareDefault(
        template: content.toFeedTemplate(),
      );
      return ShareOutcome.shared;
    } on KakaoClientException catch (error) {
      return error.reason == ClientErrorCause.notSupported
          ? ShareOutcome.unsupported
          : ShareOutcome.failed;
    } on Object {
      return ShareOutcome.failed;
    }
  }
}
