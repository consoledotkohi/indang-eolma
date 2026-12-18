import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/scan/scan_draft.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import 'scan_review_preview_card.dart';

/// 필수 안내 배너 - 앰버 배경 + 경고 아이콘 + 두 줄.
class ScanNoticeBanner extends StatelessWidget {
  const ScanNoticeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('scan-review-notice'),
      margin: const EdgeInsets.only(top: 11),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amberLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: AppColors.amber,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String line in scanReviewNoticeLines)
                  Text(
                    line,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11.5,
                      height: 1.45,
                      color: AppColors.amberText,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  scanReviewNoticeHint,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFA0812F),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 품목 카드 머리 - `인식된 품목 3` + `품목별 / 전체 엔빵` 세그먼트.
class ScanItemsHeader extends StatelessWidget {
  const ScanItemsHeader({
    super.key,
    required this.itemCount,
    required this.itemized,
    required this.onChanged,
  });

  /// 인식된 품목 수.
  final int itemCount;

  /// 품목별로 나누는 중인지.
  final bool itemized;

  /// 세그먼트 변경.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Row(
        children: <Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                const TextSpan(text: '인식된 품목 '),
                TextSpan(
                  text: '$itemCount',
                  style: const TextStyle(color: Color(0xFFB0B8C1)),
                ),
              ],
            ),
            style: AppTypography.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          _SplitSegment(itemized: itemized, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _SplitSegment extends StatelessWidget {
  const _SplitSegment({required this.itemized, required this.onChanged});

  final bool itemized;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.chipBg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SegmentButton(
            key: const Key('scan-review-split-item'),
            label: '품목별',
            selected: itemized,
            onTap: () => onChanged(true),
          ),
          _SegmentButton(
            key: const Key('scan-review-split-all'),
            label: '전체 엔빵',
            selected: !itemized,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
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
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? AppColors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1A191F28),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppTypography.captionSm.copyWith(
            fontSize: 10.5,
            color: selected ? AppColors.textPrimary : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// 품목 1줄 - 이름·수량·금액 인라인 편집, 품목 참여자, 수정 시트 열기.
class ScanItemRow extends StatelessWidget {
  const ScanItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.members,
    required this.currency,
    required this.rate,
    required this.itemized,
    required this.nameController,
    required this.nameFocus,
    required this.amountController,
    required this.amountFocus,
    required this.onNameChanged,
    required this.onAmountChanged,
    required this.onEdit,
    required this.onEditParticipants,
  });

  /// 목록에서의 위치(키 접미사).
  final int index;

  /// 그릴 품목.
  final ScanDraftItem item;

  /// 모임 참여자(모임 순서).
  final List<Member> members;

  /// 결제 통화 코드.
  final String currency;

  /// 1 통화 단위당 원. 원화면 null.
  final double? rate;

  /// 품목별 분배인지(아니면 전체 엔빵 - 참여자 편집 불가).
  final bool itemized;

  /// 이름 입력 컨트롤러.
  final TextEditingController nameController;

  /// 이름 입력 포커스.
  final FocusNode nameFocus;

  /// 금액 입력 컨트롤러.
  final TextEditingController amountController;

  /// 금액 입력 포커스.
  final FocusNode amountFocus;

  /// 이름 변경.
  final ValueChanged<String> onNameChanged;

  /// 줄 금액 변경.
  final ValueChanged<String> onAmountChanged;

  /// 수정 시트 열기.
  final VoidCallback onEdit;

  /// 품목 참여자 고르기.
  final VoidCallback onEditParticipants;

  @override
  Widget build(BuildContext context) {
    final bool isKrw = currency == CurrencyCodes.krw;
    final int krw = rate == null
        ? item.lineAmount.round()
        : (item.lineAmount * rate!).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('scan-item-name-$index'),
                  controller: nameController,
                  focusNode: nameFocus,
                  textInputAction: TextInputAction.done,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 13.5,
                    letterSpacing: -0.27,
                    color: AppColors.textPrimary,
                  ),
                  cursorColor: AppColors.primary,
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    contentPadding: EdgeInsets.only(bottom: 2),
                    hintText: '품목 이름',
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Color(0xFFDCE6F5),
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: onNameChanged,
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onEdit,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7F9),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '×${item.quantity}',
                    key: Key('scan-item-qty-$index'),
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 72,
                child: TextField(
                  key: Key('scan-item-amount-$index'),
                  controller: amountController,
                  focusNode: amountFocus,
                  textAlign: TextAlign.right,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                  cursorColor: AppColors.primary,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    contentPadding: const EdgeInsets.only(bottom: 2),
                    suffixText: isKrw ? '원' : currency,
                    suffixStyle: AppTypography.captionSm.copyWith(
                      fontSize: 9.5,
                      color: AppColors.textTertiary,
                    ),
                    enabledBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Color(0xFFDCE6F5),
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: onAmountChanged,
                ),
              ),
              if (!isKrw) ...<Widget>[
                const SizedBox(width: 6),
                SizedBox(
                  width: 58,
                  child: Text(
                    formatWon(krw),
                    key: Key('scan-item-krw-$index'),
                    textAlign: TextAlign.right,
                    style: AppTypography.numeric(
                      AppTypography.captionSm.copyWith(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(
                width: 22,
                height: 22,
                child: IconButton(
                  key: Key('scan-item-edit-$index'),
                  onPressed: onEdit,
                  padding: EdgeInsets.zero,
                  tooltip: '품목 수정',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: nameFocus.hasFocus
                        ? AppColors.primary
                        : const Color(0xFFB0B8C1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GestureDetector(
            key: Key('scan-item-split-$index'),
            onTap: itemized ? onEditParticipants : null,
            behavior: HitTestBehavior.opaque,
            child: _ItemSplitLine(
              index: index,
              item: item,
              members: members,
              enabled: itemized,
            ),
          ),
        ],
      ),
    );
  }
}

/// 품목 참여자 줄 - 앞 글자 아바타 + `3명 나눔` / `현우 제외 · 2명 나눔`.
class _ItemSplitLine extends StatelessWidget {
  const _ItemSplitLine({
    required this.index,
    required this.item,
    required this.members,
    required this.enabled,
  });

  final int index;
  final ScanDraftItem item;
  final List<Member> members;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final List<Member> excluded = <Member>[
      for (final Member member in members)
        if (!item.participantIds.contains(member.id)) member,
    ];
    final bool hasExcluded = excluded.isNotEmpty;
    final String label = hasExcluded
        ? '${excluded.map((Member member) => member.name).join(', ')} 제외 · '
              '${item.participantIds.length}명 나눔'
        : '${item.participantIds.length}명 나눔';
    // 아바타는 모임 순서대로 최대 4명만 그린다(그 뒤는 +N).
    final List<Member> shown = members.take(4).toList();
    final int rest = members.length - shown.length;

    return Row(
      children: <Widget>[
        for (final Member member in shown)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: _MiniAvatar(
              name: member.name,
              excluded: !item.participantIds.contains(member.id),
            ),
          ),
        if (rest > 0)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Text(
              '+$rest',
              style: AppTypography.captionSm.copyWith(
                fontSize: 9.5,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            label,
            key: Key('scan-item-split-label-$index'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.captionSm.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: hasExcluded ? AppColors.primary : AppColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniAvatar extends StatelessWidget {
  const _MiniAvatar({required this.name, required this.excluded});

  final String name;
  final bool excluded;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 19,
      height: 19,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: excluded ? const Color(0xFFEDF0F3) : AppColors.primarySoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1),
        style: AppTypography.captionSm.copyWith(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0,
          color: excluded ? const Color(0xFFA8B0BA) : AppColors.primaryDeep,
        ),
      ),
    );
  }
}

/// `+ 품목 직접 추가` 줄.
class ScanAddItemRow extends StatelessWidget {
  const ScanAddItemRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('scan-review-add-item'),
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.add, size: 13, color: AppColors.textTertiary),
            const SizedBox(width: 5),
            Text(
              '품목 직접 추가',
              style: AppTypography.captionSm.copyWith(
                fontSize: 11.5,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
