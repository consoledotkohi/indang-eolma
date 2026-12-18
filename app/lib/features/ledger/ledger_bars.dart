import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

// ── 상단 바 ──────────────────────────────────────────────────────────

class LedgerTopBar extends StatelessWidget implements PreferredSizeWidget {
  const LedgerTopBar({super.key, required this.title, required this.onBack, this.onMenu});

  final String title;
  final VoidCallback onBack;
  final VoidCallback? onMenu;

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
              onPressed: onBack,
              tooltip: '뒤로',
              icon: const Icon(
                Icons.chevron_left,
                size: 24,
                color: AppColors.textPrimary,
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSm,
              ),
            ),
            if (onMenu != null)
              IconButton(
                onPressed: onMenu,
                tooltip: '모임 메뉴',
                icon: const Icon(
                  Icons.more_horiz,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── 하단 버튼 ────────────────────────────────────────────────────────

class LedgerBottomBar extends StatelessWidget {
  const LedgerBottomBar({super.key, required this.onAddExpense, required this.onSettle});

  final VoidCallback onAddExpense;
  final VoidCallback onSettle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x00F8F9FA), AppColors.bg],
          stops: <double>[0, 0.62],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 104,
              height: 54,
              child: OutlinedButton(
                key: const Key('ledger-add-expense'),
                onPressed: onAddExpense,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  backgroundColor: AppColors.card,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 14.5),
                  padding: EdgeInsets.zero,
                ),
                child: const Text('+ 지출 추가'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  key: const Key('ledger-settle'),
                  onPressed: onSettle,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: const Text('정산 결과 보기'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
