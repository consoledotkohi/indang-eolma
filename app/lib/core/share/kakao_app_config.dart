/// 카카오 디벨로퍼스 앱 `인당얼마`(App ID 1699399)의 클라이언트 키.
///
/// 여기 있는 두 키는 앱 바이너리·웹 번들에 그대로 들어가는 **공개 클라이언트 키**다
/// (네이티브 앱 키·JavaScript 키). 카카오는 이 키를 앱에 넣고 플랫폼 번들·도메인으로
/// 호출자를 구분하므로 레포가 Public이어도 이 두 키는 숨기는 값이 아니다.
///
/// 반대로 **REST API 키**(서버에서만 쓰는 키)와 어드민 키는 절대 이 파일에 두지
/// 않는다. 서버가 필요하면 `proxy/`의 시크릿(Cloudflare Workers 환경 변수)으로만 둔다.
///
/// 빌드할 때 다른 앱(테스트용 카카오 앱 등)으로 바꾸려면:
/// `flutter build web --dart-define=KAKAO_NATIVE_APP_KEY=... --dart-define=KAKAO_JAVASCRIPT_APP_KEY=...`
abstract final class KakaoAppConfig {
  /// 카카오 디벨로퍼스 앱 ID — 콘솔에서 앱을 찾을 때만 쓰는 식별자.
  static const String appId = '1699399';

  /// 네이티브 앱 키 — Android `com.indangeolma.indang_eolma`,
  /// iOS `com.indangeolma.indangEolma` 번들이 등록되어 있다.
  /// Android 매니페스트의 `kakao{NATIVE_APP_KEY}` 스킴과 같은 값이어야 한다.
  static const String nativeAppKey = String.fromEnvironment(
    'KAKAO_NATIVE_APP_KEY',
    defaultValue: '662c1f9e7f4de516f4e096256e3018ff',
  );

  /// JavaScript 키 — 웹 도메인 `https://consoledotkohi.github.io`가 등록되어 있다.
  static const String javaScriptAppKey = String.fromEnvironment(
    'KAKAO_JAVASCRIPT_APP_KEY',
    defaultValue: '05b4cb00b9c1edff7ae2ef71eb217bd9',
  );

  /// 카톡으로 보낸 카드가 가리키는 웹 데모 — GitHub Pages(`gh-pages`) 주소.
  /// 카카오 로그인·공유에 등록된 도메인이라 `web_url`로 그대로 쓸 수 있다.
  static const String webDemoUrl =
      'https://consoledotkohi.github.io/indang-eolma/';

  /// 피드 카드 썸네일 — 같은 데모에 올라가 있는 앱 아이콘(512×512).
  static const String feedImageUrl =
      'https://consoledotkohi.github.io/indang-eolma/icons/Icon-512.png';
}
