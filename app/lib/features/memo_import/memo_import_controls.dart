import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

// ── 작은 알약 · 메뉴 ────────────────────────────────────────────────

class MemoPill extends StatelessWidget {
  const MemoPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: selected ? AppColors.primarySoft : AppColors.chipBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: AppTypography.label.copyWith(
                color: selected
                    ? AppColors.primaryDeep
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 통화·차수 고르는 알약 - 누르면 아래로 메뉴가 열린다.
class MemoMenuPill<T> extends StatelessWidget {
  const MemoMenuPill({
    super.key,
    required this.label,
    required this.items,
    required this.selected,
    required this.itemLabel,
    required this.onSelected,
    this.extraItem,
  });

  final String label;
  final List<T> items;
  final T? selected;
  final String Function(T item) itemLabel;
  final ValueChanged<T?> onSelected;

  /// 목록 끝에 붙는 `없음` 항목(값은 null).
  final String? extraItem;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<Object?>(
      tooltip: label,
      position: PopupMenuPosition.under,
      color: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (Object? value) {
        if (value == null) {
          onSelected(null);
        } else {
          onSelected(value as T);
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<Object?>>[
        for (final T item in items)
          PopupMenuItem<Object?>(
            value: item,
            child: Text(
              itemLabel(item),
              style: AppTypography.body.copyWith(
                color: item == selected
                    ? AppColors.primaryDeep
                    : AppColors.textPrimary,
              ),
            ),
          ),
        if (extraItem != null)
          PopupMenuItem<Object?>(
            value: null,
            child: Text(
              extraItem!,
              style: AppTypography.body.copyWith(
                color: selected == null
                    ? AppColors.primaryDeep
                    : AppColors.textSecondary,
              ),
            ),
          ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.chipBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: AppTypography.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.expand_more,
              size: 14,
              color: AppColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
