import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/storage/app_prefs.dart';
import 'package:indang_eolma/features/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

void main() {
  group('온보딩 — 최초 실행', () {
    testWidgets('처음 열면 가이드 1장이 먼저 뜨고 홈은 뒤에 있다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      final MemoryAppPrefs prefs = MemoryAppPrefs();
      await pumpApp(tester, prefs: prefs);

      expect(find.byKey(const Key('onboarding-screen')), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('차수별 인원 출입,\n터치 한 번'), findsOneWidget);
      expect(find.byKey(const Key('onboarding-next')), findsOneWidget);
      expect(find.text('다음'), findsOneWidget);
      expect(prefs.onboardingCompleted, isFalse);
    });

    testWidgets('다음으로 세 장을 넘기면 시작하기가 홈으로 데려간다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      final MemoryAppPrefs prefs = MemoryAppPrefs();
      await pumpApp(tester, prefs: prefs);

      await tester.tap(find.byKey(const Key('onboarding-next')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.text('메모 복붙 &\n영수증 검수'), findsOneWidget);

      await tester.tap(find.byKey(const Key('onboarding-next')));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      expect(find.text('해외 환율 &\n카톡 공유 영수증'), findsOneWidget);
      // 마지막 장에서만 CTA 문구가 바뀐다.
      expect(find.byKey(const Key('onboarding-next')), findsNothing);
      expect(find.text('인당얼마 시작하기'), findsOneWidget);

      await tester.tap(find.byKey(const Key('onboarding-start')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding-screen')), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byKey(const Key('home-new-party')), findsOneWidget);
      expect(prefs.onboardingCompleted, isTrue);
    });

    testWidgets('건너뛰기로도 홈에 들어가고 완료가 저장된다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      final MemoryAppPrefs prefs = MemoryAppPrefs();
      await pumpApp(tester, prefs: prefs);

      await tester.tap(find.byKey(const Key('onboarding-skip')));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(prefs.onboardingCompleted, isTrue);
    });

    testWidgets('옆으로 넘겨도 같은 장이 보인다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      await pumpApp(tester, prefs: MemoryAppPrefs());

      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();

      expect(find.text('2 / 3'), findsOneWidget);
    });
  });

  group('온보딩 — 다시 실행·다시 보기', () {
    testWidgets('가이드를 마친 뒤 실행하면 홈에서 바로 시작한다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      await pumpApp(tester, prefs: MemoryAppPrefs(onboardingCompleted: true));

      expect(find.byKey(const Key('onboarding-screen')), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('모임 정산, 한 번에'), findsOneWidget);
    });

    testWidgets('설정의 사용 가이드 다시 보기로 언제든 열고 닫을 수 있다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      final MemoryAppPrefs prefs = MemoryAppPrefs(onboardingCompleted: true);
      await pumpApp(tester, prefs: prefs);

      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      expect(find.text('사용 가이드 다시 보기'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-replay-onboarding')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding-screen')), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);

      // 다시 보기는 완료 여부를 건드리지 않고 화면만 닫는다.
      await tester.tap(find.byKey(const Key('onboarding-skip')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding-screen')), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(prefs.onboardingCompleted, isTrue);
    });
  });

  group('AppPrefs — 저장', () {
    test('메모리 설정은 완료 여부를 그대로 들고 있다', () async {
      final MemoryAppPrefs prefs = MemoryAppPrefs();
      expect(prefs.onboardingCompleted, isFalse);
      await prefs.setOnboardingCompleted(true);
      expect(prefs.onboardingCompleted, isTrue);
    });
  });
}
