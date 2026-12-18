import 'package:material_ui/material_ui.dart';

import 'toss_bridge.dart';

/// [TossBridge]를 화면 트리에 내려 주는 스코프.
///
/// 앱이 만든 브리지 하나를 배너([TossBannerController])·공유([])·클립보드 헬퍼가 같이
/// 쓰고, 테스트는 가짜 브리지를 꽂아 SDK 없이 흐름을 확인한다. 스코프가 없으면 null이며,
/// 헬퍼들은 기본 브리지(`createTossBridge()`)로 넘어간다.
class TossBridgeScope extends InheritedWidget {
  const TossBridgeScope({
    super.key,
    required this.bridge,
    required super.child,
  });

  /// 이 실행의 토스 JS 브리지.
  final TossBridge bridge;

  /// 가장 가까운 스코프의 브리지 — 없으면 null.
  static TossBridge? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TossBridgeScope>()
        ?.bridge;
  }

  @override
  bool updateShouldNotify(TossBridgeScope oldWidget) =>
      bridge != oldWidget.bridge;
}
