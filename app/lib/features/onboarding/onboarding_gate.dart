import 'package:material_ui/material_ui.dart';

import '../../core/storage/app_prefs.dart';
import '../home/home_screen.dart';
import 'onboarding_screen.dart';

/// 앱을 열 때 첫 화면을 정한다 — 최초 실행이면 가이드, 이미 봤으면 홈.
///
/// 완료 여부는 [AppPrefs]에 저장하므로 두 번 다시 뜨지 않는다. 가이드를 마치거나
/// `건너뛰기`를 누르면 그 자리에서 홈으로 바뀌고, 설정의 `사용 가이드 다시 보기`는
/// 이 게이트를 거치지 않고 [OnboardingScreen]을 따로 띄운다.
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({super.key, required this.prefs});

  /// 앱 설정 — 최초 실행 가이드 완료 여부를 읽고 쓴다.
  final AppPrefs prefs;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  late bool _completed = widget.prefs.onboardingCompleted;

  /// 가이드를 마쳤다 — 저장한 뒤 홈으로 넘긴다.
  ///
  /// 저장이 실패해도(웹 사생활 보호 모드 등) 화면은 홈으로 넘어간다. 그때는 다음
  /// 실행에 가이드가 한 번 더 뜰 뿐, 앱을 막지 않는다.
  Future<void> _finish() async {
    await widget.prefs.setOnboardingCompleted(true);
    if (!mounted) {
      return;
    }
    setState(() => _completed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_completed) {
      return const HomeScreen();
    }
    return OnboardingScreen(onDone: _finish);
  }
}
