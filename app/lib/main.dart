import 'package:material_ui/material_ui.dart';

import 'core/license/app_licenses.dart';
import 'core/state/party_controller.dart';
import 'core/state/party_scope.dart';
import 'core/storage/app_prefs.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_gate.dart';
import 'platform/app_services.dart';

/// 앱 진입점 — 저장소는 플랫폼에 맞게 `platform/app_services.dart`가 고른다.
///
/// 저장 폴더(모바일)와 `localStorage`(웹) 중 어느 쪽도 실패로 앱을 막지 않는다:
/// 저장소는 메모리로 물러나고 화면은 그대로 뜬다.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 번들 폰트(Pretendard) 라이선스를 Flutter 라이선스 목록에 더한다.
  AppLicenses.register();
  final AppServices services = await createAppServices();
  runApp(
    IndangEolmaApp(controller: services.controller, prefs: services.prefs),
  );
}

/// 인당얼마 — 총무 모임 정산·더치페이.
class IndangEolmaApp extends StatelessWidget {
  const IndangEolmaApp({
    super.key,
    required this.controller,
    required this.prefs,
  });

  /// 모임 목록 상태(저장소 포함).
  final PartyController controller;

  /// 앱 설정 — 첫 실행 가이드를 이미 봤는지 판단한다.
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    return PartyScope(
      controller: controller,
      child: MaterialApp(
        title: '인당얼마',
        debugShowCheckedModeBanner: false,
        // 기획서 v1.1: 라이트 모드 고정. 기기 다크 모드 설정을 따르지 않는다.
        theme: AppTheme.light,
        themeMode: ThemeMode.light,
        home: OnboardingGate(prefs: prefs),
      ),
    );
  }
}
