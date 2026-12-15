import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_typography.dart';

void main() {
  runApp(const IndangEolmaApp());
}

/// 인당얼마 — 총무 모임 정산·더치페이.
class IndangEolmaApp extends StatelessWidget {
  const IndangEolmaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '인당얼마',
      debugShowCheckedModeBanner: false,
      // 기획서 v1.1: 라이트 모드 고정. 기기 다크 모드 설정을 따르지 않는다.
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      home: const StartScreen(),
    );
  }
}

/// Commit 1 골격 확인용 최소 화면.
///
/// 실제 ① 홈 / ② 모임 상세 화면은 Commit 3에서 이 자리에 들어간다.
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: 12),
              Text('인당얼마', style: AppTypography.titleLg),
              const Spacer(),
              Row(
                children: <Widget>[
                  SvgPicture.asset(
                    'assets/icons/coin_character.svg',
                    width: 64,
                    height: 64,
                  ),
                  const SizedBox(width: 10),
                  SvgPicture.asset(
                    'assets/icons/receipt_character.svg',
                    width: 56,
                    height: 66,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                '차수별 인원부터 해외 환율까지',
                style: AppTypography.title.copyWith(
                  color: AppColors.primaryDeep,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '헷갈리지 않는 정산',
                style: AppTypography.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                '프로젝트 골격 · Commit 1',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
