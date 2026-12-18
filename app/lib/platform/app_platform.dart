/// 빌드 플랫폼 — `--dart-define=PLATFORM=toss|web|app` (기본 `default`).
///
/// 브랜치를 쪼개지 않고 하나의 `main`에서 토스 미니앱(`PLATFORM=toss`) 빌드만 광고·토스
/// 공유처럼 다른 길을 타게 하는 스위치다. 아무것도 안 넘긴 기본 빌드와 `web`·`app` 빌드는
/// 지금까지와 똑같이 동작한다(광고 영역·토스 브리지 없음).
library;

/// 앱을 빌드한 대상 플랫폼.
enum AppPlatform {
  /// 일반 빌드(기본값) — gh-pages 웹 데모와 모바일 앱이 함께 쓰는 기본값.
  standard('default'),

  /// 일반 웹 빌드.
  web('web'),

  /// iOS·Android 네이티브 앱 빌드.
  app('app'),

  /// 토스 미니앱(앱인토스 `.ait`) WebView 빌드.
  toss('toss');

  const AppPlatform(this.defineValue);

  /// `--dart-define=PLATFORM=`에 적는 값.
  final String defineValue;

  /// 빌드에 넣은 값 — 아무것도 안 넘겼거나 모르는 값이면 [standard].
  static AppPlatform get fromEnvironment =>
      parse(const String.fromEnvironment('PLATFORM'));

  /// 문자열을 플랫폼으로 바꾼다(빈 문자열·모르는 값은 [standard]).
  static AppPlatform parse(String value) {
    final String normalized = value.trim().toLowerCase();
    for (final AppPlatform platform in AppPlatform.values) {
      if (platform.defineValue == normalized) {
        return platform;
      }
    }
    return AppPlatform.standard;
  }

  /// 토스 미니앱 빌드인지 — 배너 광고·토스 공유·토스 저장을 이 값으로 가른다.
  bool get isToss => this == AppPlatform.toss;
}
