import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/links/app_links.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

void main() {
  group('개인정보처리방침 링크', () {
    test('스토어 제출용 주소는 GitHub Pages의 privacy.html을 가리킨다', () {
      expect(
        AppLinks.privacyPolicy.toString(),
        'https://consoledotkohi.github.io/indang-eolma/privacy.html',
      );
    });

    testWidgets('설정 시트에 개인정보처리방침 항목이 있다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      await pumpApp(tester, seedSamples: false);

      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-privacy-policy')), findsOneWidget);
      expect(find.text('개인정보처리방침'), findsOneWidget);
      expect(find.text('인당얼마가 정보를 다루는 방법'), findsOneWidget);
    });
  });
}
