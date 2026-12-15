import 'package:material_ui/material_ui.dart';

import '../../core/engine/settlement_engine.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';

/// `정산 결과 보기` 임시 시트 — Commit 4 전까지 정산 엔진 결과를 그대로 보여 준다.
///
/// 사람별 순액(받을 돈/보낼 돈)과 최소 송금 목록, 합계 0원 검증만 담는다.
/// 절사 단위 선택·영수증 카드·카톡 공유는 Commit 4에서 이 자리를 대체한다.
class SettlementPreviewSheet extends StatelessWidget {
  const SettlementPreviewSheet({super.key, required this.party});

  /// 정산할 모임.
  final Party party;

  /// 시트를 연다.
  static Future<void> show(BuildContext context, Party party) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      barrierColor: const Color(0x66191F28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => SettlementPreviewSheet(party: party),
    );
  }

  @override
  Widget build(BuildContext context) {
    final SettlementResult result = SettlementEngine.calculate(party: party);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E8EB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('정산 결과', style: AppTypography.title),
            const SizedBox(height: 4),
            Text(
              '절사 단위 선택과 영수증 카드는 다음 업데이트에서 붙습니다',
              style: AppTypography.captionSm.copyWith(
                color: AppColors.textTertiary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _Metric(
                      label: '총 지출',
                      value: formatWon(result.totalSpentKrw),
                    ),
                  ),
                  Expanded(
                    child: _Metric(
                      label: '1인 평균',
                      value: formatWon(result.averagePerHeadKrw),
                    ),
                  ),
                  Expanded(
                    child: _Metric(
                      label: '남은 공금',
                      value: formatSignedWon(result.remainingPoolKrw),
                      color: result.remainingPoolKrw < 0
                          ? AppColors.red
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (result.remainingPoolKrw < 0) ...<Widget>[
              const SizedBox(height: 10),
              _AmberNote(
                '공금이 ${formatWon(-result.remainingPoolKrw)} 모자라 총무가 대납했어요',
              ),
            ],
            const SizedBox(height: 16),
            Text(
              '사람별 정산',
              style: AppTypography.captionSm.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 6),
            for (final MemberBalance balance in result.balances)
              _BalanceRow(party: party, balance: balance),
            const SizedBox(height: 8),
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Text(
                  '합계',
                  style: AppTypography.captionSm.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                const Spacer(),
                Text(
                  formatWon(result.balanceSumKrw),
                  key: const Key('settlement-sum-total'),
                  style: AppTypography.numeric(
                    AppTypography.bodyStrong.copyWith(
                      color: AppColors.greenDeep,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '보낼 돈',
              style: AppTypography.captionSm.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 6),
            if (result.transfers.isEmpty)
              Text(
                '주고받을 돈이 없어요',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              )
            else
              for (final Transfer transfer in result.transfers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${_name(party, transfer.fromMemberId)} → '
                          '${_name(party, transfer.toMemberId)}',
                          style: AppTypography.bodyStrong,
                        ),
                      ),
                      Text(
                        formatWon(transfer.amountKrw),
                        style: AppTypography.numeric(
                          AppTypography.bodyStrong.copyWith(
                            color: AppColors.primaryDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button,
                ),
                child: const Text('닫기'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _name(Party party, String memberId) {
    return party.memberById(memberId)?.name ?? memberId;
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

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
          style: AppTypography.numeric(
            AppTypography.bodyStrong.copyWith(
              fontSize: 14,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _BalanceRow extends StatelessWidget {
  const _BalanceRow({required this.party, required this.balance});

  final Party party;
  final MemberBalance balance;

  @override
  Widget build(BuildContext context) {
    final Member? member = party.memberById(balance.memberId);
    final String name = member?.name ?? balance.memberId;
    final bool receiving = balance.isReceiving;
    final bool sending = balance.isSending;
    final String label = receiving ? '받을 돈' : (sending ? '보낼 돈' : '정산 완료');
    final Color color = receiving
        ? AppColors.primary
        : (sending ? AppColors.red : AppColors.greenDeep);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: member?.isLeader == true
                  ? AppColors.gold
                  : AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              name.isEmpty ? '?' : name.substring(0, 1),
              style: AppTypography.captionSm.copyWith(
                fontSize: 10,
                color: member?.isLeader == true
                    ? const Color(0xFF7A5410)
                    : AppColors.primaryDeep,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(name, style: AppTypography.bodyStrong.copyWith(fontSize: 13)),
          if (member?.isLeader == true) ...<Widget>[
            const SizedBox(width: 3),
            Text(
              '총무',
              style: AppTypography.captionSm.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
          ],
          const Spacer(),
          Text(
            label,
            style: AppTypography.captionSm.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 84,
            child: Text(
              formatWon(balance.netKrw.abs()),
              textAlign: TextAlign.right,
              style: AppTypography.numeric(
                AppTypography.bodyStrong.copyWith(fontSize: 13, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmberNote extends StatelessWidget {
  const _AmberNote(this.text);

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
            size: 13,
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
