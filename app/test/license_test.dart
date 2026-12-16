import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/license/app_licenses.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

void main() {
  group('오픈소스 라이선스 고지', () {
    testWidgets('등록하면 Pretendard 폰트 라이선스가 기본 라이선스 목록에 들어간다', (
      WidgetTester tester,
    ) async {
      // 한 번만 더해진다 — 여러 번 불러도 목록에 한 항목만 남는다.
      AppLicenses.register();
      AppLicenses.register();

      final List<LicenseEntry> entries = await LicenseRegistry.licenses
          .where((LicenseEntry entry) => entry.packages.contains('Pretendard'))
          .toList();

      expect(entries, hasLength(1));
      final String text = entries.single.paragraphs
          .map((LicenseParagraph paragraph) => paragraph.text)
          .join('\n');
      expect(text, contains('Copyright © 2023 Kil Hyung-jin'));
      expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
      expect(text, contains('PREAMBLE'));
      expect(text, contains('DISCLAIMER'));
    });

    testWidgets('설정 시트의 오픈소스 라이선스에서 라이선스 화면을 열고 Pretendard를 본다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      AppLicenses.register();
      await pumpApp(tester);

      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();

      expect(find.text('오픈소스 라이선스'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-open-source-licenses')));
      await tester.pumpAndSettle();

      // 앱 이름 · 버전 · 저작권이 라이선스 화면 머리에 뜬다.
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text(AppLicenses.appName), findsOneWidget);
      expect(find.text(AppLicenses.appVersion), findsOneWidget);
      expect(find.text(AppLicenses.appLegalese), findsOneWidget);

      // 라이트 테마와 Pretendard 폰트를 그대로 물려받는다.
      final BuildContext pageContext = tester.element(find.byType(LicensePage));
      final ThemeData theme = Theme.of(pageContext);
      expect(theme.brightness, Brightness.light);
      expect(theme.textTheme.titleMedium?.fontFamily, 'Pretendard');

      // 목록에서 Pretendard를 찾아 누르면 OFL 전문이 보인다.
      await tester.scrollUntilVisible(
        find.text('Pretendard'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Pretendard'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Kil Hyung-jin'), findsOneWidget);
      expect(find.textContaining('SIL Open Font License'), findsOneWidget);
    });
  });
}
