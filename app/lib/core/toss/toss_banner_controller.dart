import 'package:flutter/foundation.dart';

import 'toss_bridge.dart';

/// 토스 배너 광고 설정 — 빌드할 때 `--dart-define=TOSS_AD_GROUP_ID=...`로 바꾼다.
abstract final class TossBannerConfig {
  /// 앱인토스 콘솔에서 발급한 광고 그룹 ID.
  ///
  /// 아직 발급 전이라 공식 테스트용 리스트형 배너 ID를 기본값으로 둔다.
  /// 콘솔에서 실제 ID를 받으면 `toss/scripts/build-web.mjs`가 환경 변수
  /// `TOSS_AD_GROUP_ID`를 그대로 `--dart-define`으로 넘긴다.
  static const String adGroupId = String.fromEnvironment(
    'TOSS_AD_GROUP_ID',
    defaultValue: 'ait-ad-test-banner-id',
  );

  /// 문구형 배너의 기본 높이(px) — `toss/src/bridge.ts`의 `BANNER_HEIGHT`와 같다.
  static const double bannerHeight = 88;
}

/// 배너 슬롯 상태.
enum TossBannerStatus {
  /// 광고 자리를 비우지 않는다 — 일반 빌드, 또는 못 붙임·재고 없음·실패.
  hidden,

  /// SDK가 초기화·렌더 중 — 광고가 뜨는 순간 화면이 밀리지 않게 자리를 미리 잡아 둔다.
  loading,

  /// 광고가 그려졌다 — 자리를 유지한다.
  visible,
}

/// 토스 배너 광고 슬롯 상태 — Flutter 쪽에서 "아래 자리를 비울지"를 정한다.
///
/// [enabled]는 토스 빌드(`--dart-define=PLATFORM=toss`)일 때만 true다. 실제 광고 부착은
/// [TossBridge]가 `Ads.initializeBanner`·`Ads.attachBanner`를 불러 하고, 결과는 콜백으로
/// 돌아온다. 광고를 못 붙이거나 재고가 없으면(`onNoFill`·`onAdFailedToRender`) 자리를
/// 즉시 접어 빈 공간이 남지 않게 한다.
class TossBannerController extends ChangeNotifier {
  TossBannerController({
    required this.enabled,
    required this.adGroupId,
    required this.bridge,
  });

  /// 토스 빌드인지 — false면 [attach]를 불러도 아무 일도 하지 않는다.
  final bool enabled;

  /// 광고 그룹 ID(테스트 ID 또는 콘솔 발급 ID).
  final String adGroupId;

  /// JS 브리지(테스트에서는 가짜 구현).
  final TossBridge bridge;

  TossBannerStatus _status = TossBannerStatus.hidden;
  bool _attached = false;
  double _bottomInset = 0;
  int _generation = 0;

  /// 지금 상태.
  TossBannerStatus get status => _status;

  /// 지금 아래쪽 광고 자리(88px + 안전영역)를 비워 둬야 하는지.
  bool get reservesSlot => enabled && _status != TossBannerStatus.hidden;

  /// 배너 붙이기를 시작한다 — 토스 빌드가 아니거나 이미 시작했으면 아무 일도 않는다.
  void attach(double bottomInset) {
    if (!enabled || _attached) {
      return;
    }
    _attached = true;
    _bottomInset = bottomInset;
    if (!bridge.isAvailable) {
      _setStatus(TossBannerStatus.hidden);
      return;
    }
    // 렌더를 기다리는 동안 자리를 먼저 잡아 둔다. 못 붙이면 콜백으로 곧바로 접힌다.
    _setStatus(TossBannerStatus.loading);
    final int generation = ++_generation;
    bridge.attachBanner(
      adGroupId: adGroupId,
      bottomInset: bottomInset,
      onRendered: () {
        if (generation == _generation) {
          _setStatus(TossBannerStatus.visible);
        }
      },
      onHidden: (String reason) {
        if (generation == _generation) {
          _setStatus(TossBannerStatus.hidden);
        }
      },
    );
  }

  /// 화면 회전 등으로 아래 안전영역(px)이 바뀌면 배너 컨테이너 여백도 맞춘다.
  void updateBottomInset(double bottomInset) {
    if (!enabled || !_attached || bottomInset == _bottomInset) {
      return;
    }
    _bottomInset = bottomInset;
    bridge.updateBannerInset(bottomInset);
  }

  /// 배너와 DOM 컨테이너를 정리한다.
  void detach() {
    if (!_attached) {
      return;
    }
    _attached = false;
    _generation += 1;
    bridge.detachBanner();
    _status = TossBannerStatus.hidden;
  }

  void _setStatus(TossBannerStatus status) {
    if (_status == status) {
      return;
    }
    _status = status;
    notifyListeners();
  }
}
