import 'package:material_ui/material_ui.dart';

import 'app_platform.dart';

/// [AppPlatform]을 화면 트리에 내려 주는 스코프.
///
/// 화면이 "토스에서는 다른 문구·다른 길"을 고를 때 이 스코프를 읽는다. 스코프가 없으면
/// 빌드 플래그([AppPlatform.fromEnvironment])를 그대로 쓴다.
class AppPlatformScope extends InheritedWidget {
  const AppPlatformScope({
    super.key,
    required this.platform,
    required super.child,
  });

  /// 이 실행의 빌드 플랫폼.
  final AppPlatform platform;

  /// 가장 가까운 스코프의 플랫폼 — 없으면 빌드 플래그 값.
  static AppPlatform of(BuildContext context) {
    final AppPlatformScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppPlatformScope>();
    return scope?.platform ?? AppPlatform.fromEnvironment;
  }

  @override
  bool updateShouldNotify(AppPlatformScope oldWidget) =>
      platform != oldWidget.platform;
}
