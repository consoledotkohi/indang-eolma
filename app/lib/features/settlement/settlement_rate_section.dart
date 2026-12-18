import 'package:material_ui/material_ui.dart';
import '../../core/engine/settlement_engine.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/exchange_rates.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';

// ── ① 환율 3모드 ─────────────────────────────────────────────────────

/// 외화 지출 카드 묶음 - 지출마다 환율 방식을 따로 고른다.
class SettlementRateSection extends StatelessWidget {
  const SettlementRateSection({
    super.key, required this.party,
    required this.result,
    required this.rates,
    required this.expandedExpenseId,
    required this.onSelectExpense,
    required this.onModeChange,
    required this.onEditRate,
  });

  final Party party;
  final SettlementResult? result;
  final Map<String, double> rates;
  final String? expandedExpenseId;
  final ValueChanged<String> onSelectExpense;
  final void Function(Expense expense, RateMode mode) onModeChange;
  final ValueChanged<Expense> onEditRate;

  @override
  Widget build(BuildContext context) {
    final List<Expense> foreign = <Expense>[
      for (final Expense expense in party.expenses)
        if (expense.currency != CurrencyCodes.krw) expense,
    ];

    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '환율 방식',
                style: AppTypography.titleSm.copyWith(fontSize: 13.5),
              ),
              const SizedBox(width: 5),
              Text(
                '· 지출마다 따로',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          for (final Expense expense in foreign) ...<Widget>[
            const SizedBox(height: 10),
            SettlementFxExpenseBlock(
              key: Key('fx-card-${expense.id}'),
              expense: expense,
              krwAmount: result?.krwOfExpense(expense.id),
              estimated: result?.isEstimatedExpense(expense.id) ?? false,
              rate: SettlementEngine.resolveRate(
                expense: expense,
                party: party,
                paymentRates: rates,
                settlementRates: rates,
              ),
              fallbackDate: party.createdAt,
              expanded: expandedExpenseId == expense.id,
              onTapHeader: () => onSelectExpense(expense.id),
              onModeChange: (RateMode mode) => onModeChange(expense, mode),
              onEditRate: () => onEditRate(expense),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// 외화 지출 1건 - 접혀 있으면 한 줄, 펼치면 3모드 세그먼트와 환율 상자.
class SettlementFxExpenseBlock extends StatelessWidget {
  const SettlementFxExpenseBlock({
    super.key,
    required this.expense,
    required this.krwAmount,
    required this.estimated,
    required this.rate,
    required this.fallbackDate,
    required this.expanded,
    required this.onTapHeader,
    required this.onModeChange,
    required this.onEditRate,
  });

  final Expense expense;
  final int? krwAmount;
  final bool estimated;
  final double? rate;

  /// 결제일이 없는 지출의 환율 라벨에 쓰는 날짜(모임 만든 날).
  final DateTime fallbackDate;
  final bool expanded;
  final VoidCallback onTapHeader;
  final ValueChanged<RateMode> onModeChange;
  final VoidCallback onEditRate;

  @override
  Widget build(BuildContext context) {
    final bool hasCharge = expense.krwOverride != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          onTap: onTapHeader,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: expanded ? 2 : 7),
            child: Row(
              children: <Widget>[
                SettlementRoundBadge(label: expense.roundLabel),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    expense.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyStrong.copyWith(fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  formatMoney(expense.originalAmount, expense.currency),
                  style: AppTypography.numeric(
                    AppTypography.captionSm.copyWith(
                      fontSize: 12,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
                if (!expanded) ...<Widget>[
                  const SizedBox(width: 8),
                  if (estimated)
                    SettlementEstimateTag(key: Key('fx-tag-${expense.id}'))
                  else if (hasCharge)
                    SettlementChargeTag(key: Key('fx-tag-${expense.id}')),
                  const SizedBox(width: 6),
                  Text(
                    krwAmount == null ? '—' : formatWon(krwAmount!),
                    key: Key('fx-amount-${expense.id}'),
                    style: AppTypography.numeric(
                      AppTypography.bodyStrong.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (expanded) ...<Widget>[
          const SizedBox(height: 8),
          SettlementModeSegment(
            expenseId: expense.id,
            mode: expense.rateMode,
            onSelect: onModeChange,
          ),
          const SizedBox(height: 9),
          SettlementRateBox(
            expense: expense,
            krwAmount: krwAmount,
            estimated: estimated,
            hasCharge: hasCharge,
            rate: rate,
            fallbackDate: fallbackDate,
            onTap: onEditRate,
          ),
          if (estimated)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline,
                      size: 12,
                      color: Color(0xFFE0A21E),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '환율 변동·카드 수수료로 추정치이며 실제 청구액과 다를 수 있습니다.',
                      key: Key('fx-est-note-${expense.id}'),
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFA0812F),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// `결제일 환율 | 정산일 환율 | 직접 입력` 3모드 세그먼트.
class SettlementModeSegment extends StatelessWidget {
  const SettlementModeSegment({
    super.key, required this.expenseId,
    required this.mode,
    required this.onSelect,
  });

  final String expenseId;
  final RateMode mode;
  final ValueChanged<RateMode> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          SettlementModeItem(
            key: Key('fx-mode-$expenseId-paymentDate'),
            label: '결제일 환율',
            selected: mode == RateMode.paymentDate,
            onTap: () => onSelect(RateMode.paymentDate),
          ),
          SettlementModeItem(
            key: Key('fx-mode-$expenseId-settlementDate'),
            label: '정산일 환율',
            selected: mode == RateMode.settlementDate,
            onTap: () => onSelect(RateMode.settlementDate),
          ),
          SettlementModeItem(
            key: Key('fx-mode-$expenseId-manual'),
            label: '직접 입력',
            selected: mode == RateMode.manual,
            onTap: () => onSelect(RateMode.manual),
          ),
        ],
      ),
    );
  }
}

class SettlementModeItem extends StatelessWidget {
  const SettlementModeItem({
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
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Container(
            height: 32,
            decoration: BoxDecoration(
              color: selected ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: selected
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x1F191F28),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(
                fontSize: 11.5,
                color: selected
                    ? AppColors.primaryDeep
                    : AppColors.textTertiary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 적용 환율 상자 - 왼쪽 환율(또는 청구액), 오른쪽 추정 태그와 원화 금액.
class SettlementRateBox extends StatelessWidget {
  const SettlementRateBox({
    super.key, required this.expense,
    required this.krwAmount,
    required this.estimated,
    required this.hasCharge,
    required this.rate,
    required this.fallbackDate,
    required this.onTap,
  });

  final Expense expense;
  final int? krwAmount;
  final bool estimated;
  final bool hasCharge;
  final double? rate;
  final DateTime fallbackDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String label = switch (expense.rateMode) {
      RateMode.paymentDate =>
        '적용 환율 · ${formatDotDate(expense.paidAt ?? fallbackDate)}',
      RateMode.settlementDate =>
        '적용 환율 · ${formatDotDate(ExchangeRates.referenceDate)}',
      RateMode.manual => hasCharge ? '적용 금액 · 직접 입력' : '적용 환율 · 직접 입력',
    };
    final String value = rate == null
        ? (hasCharge ? '카드 청구액' : '환율 없음')
        : '1 ${expense.currency} = ${formatRate(rate!)}원';

    return InkWell(
      key: Key('fx-edit-${expense.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFBFC),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    key: Key('fx-rate-${expense.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.numeric(
                      AppTypography.titleSm.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.48,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                if (estimated)
                  SettlementEstimateTag(key: Key('fx-tag-${expense.id}'))
                else if (hasCharge)
                  SettlementChargeTag(key: Key('fx-tag-${expense.id}')),
                const SizedBox(height: 2),
                Text(
                  krwAmount == null ? '—' : formatWon(krwAmount!),
                  key: Key('fx-amount-${expense.id}'),
                  style: AppTypography.numeric(
                    AppTypography.titleSm.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.48,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `추정` 앰버 태그.
class SettlementEstimateTag extends StatelessWidget {
  const SettlementEstimateTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '추정',
        style: AppTypography.captionSm.copyWith(
          fontSize: 10.5,
          color: AppColors.amberText,
        ),
      ),
    );
  }
}

/// `확정` 태그 - 카드 청구액으로 금액이 확정된 지출.
class SettlementChargeTag extends StatelessWidget {
  const SettlementChargeTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '확정',
        style: AppTypography.captionSm.copyWith(
          fontSize: 10.5,
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }
}

// ── 공통 조각 ────────────────────────────────────────────────────────

class SettlementRoundBadge extends StatelessWidget {
  const SettlementRoundBadge({super.key, required this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final String text = (label ?? '').trim();
    if (text.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: AppTypography.captionSm.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }
}
