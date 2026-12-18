import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/settlement_text.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/status_badge.dart';
import 'settlement_summary_card.dart';

// ── ③ 누가 누구에게 ─────────────────────────────────────────────────

class SettlementTransferCard extends StatelessWidget {
  const SettlementTransferCard({
    super.key, required this.party,
    required this.result,
    required this.onCopyTransfers,
    required this.onCopyAccount,
    required this.onRoundingChange,
  });

  final Party party;
  final SettlementResult result;
  final VoidCallback onCopyTransfers;
  final VoidCallback? onCopyAccount;
  final ValueChanged<RoundingUnit> onRoundingChange;

  @override
  Widget build(BuildContext context) {
    final String? account = SettlementText.accountLine(party);
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '누가 누구에게',
                style: AppTypography.titleSm.copyWith(fontSize: 13.5),
              ),
              const SizedBox(width: 8),
              if (result.transfers.isNotEmpty)
                StatusBadge(
                  key: const Key('settlement-transfer-count'),
                  label: '최소 ${result.transfers.length}건',
                ),
              const Spacer(),
              InkWell(
                key: const Key('settlement-copy-transfers'),
                onTap: onCopyTransfers,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.content_copy,
                        size: 12,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '복사',
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          if (result.transfers.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '주고받을 돈이 없어요',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            )
          else
            for (int i = 0; i < result.transfers.length; i++)
              SettlementTransferRow(
                party: party,
                transfer: result.transfers[i],
                showDivider: i > 0,
              ),
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.only(top: 11),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE3E7EB))),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '정산 후 잔액 합계',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textTertiary,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.check, size: 15, color: AppColors.greenDeep),
                const SizedBox(width: 4),
                Text(
                  formatWon(result.balanceSumKrw),
                  key: const Key('settlement-zero-sum'),
                  style: AppTypography.numeric(
                    AppTypography.bodyStrong.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.greenDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SettlementRoundingSegment(
            unit: result.roundingUnit,
            onSelect: onRoundingChange,
          ),
          if (account != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.credit_card,
                  size: 13,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    account,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.numeric(
                      AppTypography.captionSm.copyWith(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (onCopyAccount != null)
                  InkWell(
                    key: const Key('settlement-copy-account'),
                    onTap: onCopyAccount,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.content_copy,
                            size: 11,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '계좌 복사',
                            style: AppTypography.captionSm.copyWith(
                              fontSize: 10.5,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class SettlementTransferRow extends StatelessWidget {
  const SettlementTransferRow({
    super.key, required this.party,
    required this.transfer,
    required this.showDivider,
  });

  final Party party;
  final Transfer transfer;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final Member? from = party.memberById(transfer.fromMemberId);
    final Member? to = party.memberById(transfer.toMemberId);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            )
          : null,
      child: Row(
        children: <Widget>[
          SettlementAvatar(label: from?.initial ?? '?', size: 32, highlighted: false),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(
              Icons.arrow_forward,
              size: 13,
              color: Color(0xFFB0B8C1),
            ),
          ),
          SettlementAvatar(label: to?.initial ?? '?', size: 32, highlighted: true),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text:
                        '${from?.name ?? transfer.fromMemberId} → '
                        '${to?.name ?? transfer.toMemberId}',
                  ),
                  if (to?.isLeader == true)
                    TextSpan(
                      text: ' (총무)',
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textTertiary,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(fontSize: 12.5),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatWon(transfer.amountKrw),
            key: Key(
              'settlement-transfer-${transfer.fromMemberId}-'
              '${transfer.toMemberId}',
            ),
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
    );
  }
}

/// `1원 | 10원 | 100원` 절사 세그먼트.
class SettlementRoundingSegment extends StatelessWidget {
  const SettlementRoundingSegment({super.key, required this.unit, required this.onSelect});

  final RoundingUnit unit;
  final ValueChanged<RoundingUnit> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          for (final RoundingUnit item in RoundingUnit.values)
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: Key('settlement-round-${item.unit}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onSelect(item),
                  child: Container(
                    height: 26,
                    decoration: BoxDecoration(
                      color: unit == item ? AppColors.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: unit == item
                          ? const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x1A191F28),
                                blurRadius: 2,
                                offset: Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${item.unit}원',
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10.5,
                        color: unit == item
                            ? AppColors.textPrimary
                            : AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
