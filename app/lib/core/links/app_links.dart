import 'package:url_launcher/url_launcher.dart';

/// 앱 밖의 웹 페이지로 여는 링크 모음.
abstract final class AppLinks {
  /// 개인정보처리방침 주소. `app/web/privacy.html`을 GitHub Pages로 배포한다.
  ///
  /// 스토어(구글 플레이·앱스토어·앱인토스) 제출용 URL과 같은 주소다.
  static final Uri privacyPolicy = Uri.parse(
    'https://consoledotkohi.github.io/indang-eolma/privacy.html',
  );

  /// 개인정보처리방침을 기본 브라우저로 연다. 열지 못하면 false.
  static Future<bool> openPrivacyPolicy() async {
    try {
      return await launchUrl(
        privacyPolicy,
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      return false;
    }
  }
}
