import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/expense_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/member_chip.dart';

/// 지출 카드 — 시안 ②의 `exp`.
///
/// 카드 안의 참여자 칩을 누르면 [onToggleMember]가 불려 그 차수의 인원이 바뀌고,
/// 바뀐 참여자 집합으로 정산 엔진이 다시 계산돼 상단 요약이 갱신된다.
class ExpenseCard extends StatelessWidget {
  const ExpenseCard({
    super.key,
    required this.party,
    required this.expense,
    required this.krwAmount,
    this.onToggleMember,
  });

  /// 지출이 속한 모임(참여자 순서·기본 통화).
  final Party party;

  /// 그릴 지출.
  final Expense expense;

  /// 정산 엔진이 환산한 원화 금액(원).
  final int krwAmount;

  /// 참여자 칩 토글.
  final ValueChanged<String>? onToggleMember;

  @override
  Widget build(BuildContext context) {
    final List<String> participants = effectiveParticipantIds(party, expense);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _RoundBadge(label: expense.roundLabel),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  expense.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyStrong.copyWith(fontSize: 14.5),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatWon(krwAmount),
                style: AppTypography.numeric(
                  AppTypography.titleSm.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          _MetaLine(party: party, expense: expense, participants: participants),
          const SizedBox(height: 9),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: <Widget>[
              for (final Member member in party.members)
                MemberChip(
                  key: Key('expense-chip-${expense.id}-${member.id}'),
                  name: member.name,
                  compact: true,
                  selected: participants.contains(member.id),
                  onTap: onToggleMember == null
                      ? null
                      : () => onToggleMember!(member.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundBadge extends StatelessWidget {
  const _RoundBadge({required this.label});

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
          letterSpacing: -0.1,
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }
}

/// `100 CNY · 결제일 환율 · 공금 · 품목별 3` 같은 한 줄 메타.
class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.party,
    required this.expense,
    required this.participants,
  });

  final Party party;
  final Expense expense;
  final List<String> participants;

  @override
  Widget build(BuildContext context) {
    final List<String> parts = <String>[
      if (expense.currency != CurrencyCodes.krw) ...<String>[
        formatMoney(expense.originalAmount, expense.currency),
        _ratePart(expense),
      ],
      if (expense.isFromPool) '공금' else '${_payerName(party, expense)} 선결제',
      if (expense.isItemized)
        '품목별 ${expense.items.length}'
      else
        '${participants.length}명 균등',
    ];

    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          for (int i = 0; i < parts.length; i++) ...<InlineSpan>[
            if (i > 0)
              const TextSpan(
                text: '  ·  ',
                style: TextStyle(color: Color(0xFFC9D0D8)),
              ),
            TextSpan(text: parts[i]),
          ],
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.caption.copyWith(
        fontSize: 11.5,
        color: AppColors.textTertiary,
      ),
    );
  }

  String _ratePart(Expense expense) {
    if (expense.krwOverride != null) {
      return '청구액 기준';
    }
    if (expense.rateMode == RateMode.manual) {
      final double? rate = expense.exchangeRate;
      return rate == null ? '직접 입력' : '직접 입력 ${formatDecimal(rate)}';
    }
    return '${expense.rateMode.label} 환율';
  }

  String _payerName(Party party, Expense expense) {
    final String? id = expense.paidByMemberId;
    if (id == null) {
      return '총무';
    }
    return party.memberById(id)?.name ?? '총무';
  }
}
