import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// 검수 화면 상단 - 뒤로 · `영수증 확인` · `1 / 2` 단계 배지.
class ScanTopBar extends StatelessWidget implements PreferredSizeWidget {
  const ScanTopBar({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: <Widget>[
            IconButton(
              key: const Key('scan-review-back'),
              onPressed: onBack,
              tooltip: '뒤로',
              icon: const Icon(
                Icons.chevron_left,
                size: 24,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 2),
            Text(
              '영수증 확인',
              style: AppTypography.titleSm.copyWith(fontSize: 16.5),
            ),
            const Spacer(),
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              margin: const EdgeInsets.only(right: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.chipBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '1 / 2',
                key: const Key('scan-review-step'),
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11.5,
                  color: const Color(0xFF6B7684),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 스캔 중 · 실패 · 모임 없음 안내 화면 - 상단 바는 그대로 두고 본문만 바꾼다.
class ScanMessageScaffold extends StatelessWidget {
  const ScanMessageScaffold({
    super.key, required this.message,
    required this.onBack,
    this.showProgress = false,
    this.actions = const <Widget>[],
  });

  final String message;
  final VoidCallback onBack;
  final bool showProgress;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: ScanTopBar(onBack: onBack),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (showProgress) ...<Widget>[
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: AppColors.textTertiary),
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
