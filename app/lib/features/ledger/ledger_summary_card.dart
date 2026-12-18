import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';

// ── 요약 카드 ────────────────────────────────────────────────────────

class LedgerSummaryCard extends StatelessWidget {
  const LedgerSummaryCard({super.key, required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    final Member? leader = party.members.isEmpty
        ? null
        : (party.leader ?? party.members.first);
    final List<Expense> advanceExpenses = <Expense>[
      for (final Expense expense in party.expenses)
        if (!expense.isFromPool && expense.paidByMemberId == leader?.id)
          expense,
    ];
    final int advance = advanceExpenses.fold<int>(
      0,
      (int sum, Expense expense) =>
          sum + (result.krwOfExpense(expense.id) ?? 0),
    );
    final MemberBalance? myBalance = leader == null
        ? null
        : result.balanceOf(leader.id);
    final int myNet = myBalance?.netKrw ?? 0;
    // 공금이 모자라면 그 사실이 더 급하고, 아니면 총무 개인 선결제를 알린다.
    final String? warnText = result.remainingPoolKrw < 0
        ? '공금이 ${formatWon(-result.remainingPoolKrw)} 모자라 총무가 대납했어요'
        : (advance > 0
              ? '총무가 ${formatWon(advance)} 먼저 냈어요 · '
                    '${advanceExpenses.last.title}'
              : null);
    final String myDirection = myNet > 0
        ? '받을 돈'
        : (myNet < 0 ? '보낼 돈' : '정산 완료');
    final Color myColor = myNet > 0
        ? AppColors.primary
        : (myNet < 0 ? AppColors.red : AppColors.greenDeep);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: LedgerSummaryColumn(
                  label: '걷은 공금',
                  value: formatWon(result.pooledFundKrw),
                ),
              ),
              Container(
                width: 1,
                height: 36,
                color: AppColors.divider,
                margin: const EdgeInsets.only(right: 15),
              ),
              Expanded(
                child: LedgerSummaryColumn(
                  label: '총 지출',
                  value: formatWon(result.totalSpentKrw),
                  valueKey: const Key('ledger-summary-total'),
                ),
              ),
            ],
          ),
          if (warnText != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: LedgerAmberBanner(warnText),
            ),
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '내 정산',
                  style: AppTypography.captionSm.copyWith(
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (leader != null) ...<Widget>[
                  const SizedBox(width: 4),
                  Text(
                    '· ${leader.name}',
                    style: AppTypography.captionSm.copyWith(
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  myDirection,
                  key: const Key('ledger-my-net-direction'),
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: myColor,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  formatWon(myNet.abs()),
                  key: const Key('ledger-my-net'),
                  style: AppTypography.numeric(
                    AppTypography.titleSm.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: myColor,
                    ),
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

class LedgerSummaryColumn extends StatelessWidget {
  const LedgerSummaryColumn({
    super.key, required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTypography.captionSm.copyWith(
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          key: valueKey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.numeric(
            AppTypography.money.copyWith(fontSize: 19, letterSpacing: -0.76),
          ),
        ),
      ],
    );
  }
}

class LedgerAmberBanner extends StatelessWidget {
  const LedgerAmberBanner(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        border: Border.all(color: AppColors.amberLine),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.warning_amber_rounded,
            size: 14,
            color: Color(0xFFE08A00),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppTypography.captionSm.copyWith(
                fontSize: 11.5,
                color: AppColors.amberText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
