import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/settlement_text.dart';
import '../../core/widgets/app_card.dart';

// ── ② 참여자별 정산 ─────────────────────────────────────────────────

class SettlementParticipantsCard extends StatelessWidget {
  const SettlementParticipantsCard({super.key, required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '참여자별 정산 · ${result.roundingUnit.unit}원 단위',
            style: AppTypography.captionSm.copyWith(
              fontSize: 11,
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 6),
          for (final MemberBalance balance in result.balances)
            SettlementBalanceRow(party: party, balance: balance),
        ],
      ),
    );
  }
}

class SettlementBalanceRow extends StatelessWidget {
  const SettlementBalanceRow({super.key, required this.party, required this.balance});

  final Party party;
  final MemberBalance balance;

  @override
  Widget build(BuildContext context) {
    final Member? member = party.memberById(balance.memberId);
    final String name = member?.name ?? balance.memberId;
    final String direction = balance.isReceiving
        ? '받음'
        : (balance.isSending ? '보냄' : '');
    final Color color = balance.isReceiving
        ? AppColors.primary
        : (balance.isSending ? AppColors.red : AppColors.greenDeep);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          SettlementAvatar(label: member?.initial ?? '?', size: 22, highlighted: false),
          const SizedBox(width: 9),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: name),
                  if (member?.isLeader == true)
                    TextSpan(
                      text: ' (총무)',
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10.5,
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
          Text(
            '소비 ${formatThousands(balance.spentKrw)}',
            key: Key('settlement-spent-${balance.memberId}'),
            style: AppTypography.numeric(
              AppTypography.captionSm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  if (direction.isNotEmpty)
                    TextSpan(
                      text: '$direction ',
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  TextSpan(text: formatWon(balance.netKrw.abs())),
                ],
              ),
              key: Key('settlement-balance-${balance.memberId}'),
              textAlign: TextAlign.right,
              maxLines: 1,
              style: AppTypography.numeric(
                AppTypography.label.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── ④ 요약 ──────────────────────────────────────────────────────────

class SettlementSummaryCard extends StatelessWidget {
  const SettlementSummaryCard({super.key, required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                '총 지출',
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  formatWon(result.totalSpentKrw),
                  key: const Key('settlement-total'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.numeric(
                    AppTypography.money.copyWith(
                      fontSize: 17,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '1인 평균',
                style: AppTypography.captionSm.copyWith(
                  fontSize: 10.5,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                formatWon(result.averagePerHeadKrw),
                key: const Key('settlement-average'),
                style: AppTypography.numeric(
                  AppTypography.captionSm.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.only(top: 9),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '적용 환율',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    SettlementText.rateSummary(party: party, result: result),
                    key: const Key('settlement-rate-summary'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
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

class SettlementBottomBar extends StatelessWidget {
  const SettlementBottomBar({super.key, required this.onShare});

  final VoidCallback onShare;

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
        child: SizedBox(
          height: 54,
          child: FilledButton(
            key: const Key('settlement-share-cta'),
            onPressed: onShare,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              ),
              textStyle: AppTypography.button,
            ),
            child: const Text('공유 영수증 만들기'),
          ),
        ),
      ),
    );
  }
}

class SettlementAvatar extends StatelessWidget {
  const SettlementAvatar({
    super.key, required this.label,
    required this.size,
    required this.highlighted,
  });

  final String label;
  final double size;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primary : const Color(0xFFEFF3F8),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppTypography.captionSm.copyWith(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
          color: highlighted ? Colors.white : const Color(0xFF5A6573),
        ),
      ),
    );
  }
}

class SettlementNoticeCard extends StatelessWidget {
  const SettlementNoticeCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        border: Border.all(color: AppColors.amberLine),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 14,
              color: Color(0xFFE08A00),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTypography.caption.copyWith(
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
