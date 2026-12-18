import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';

/// 합계 카드 - 결제 통화 합계 · 원화 환산 · 1인 금액 · 환율 캡션.
class ScanTotalCard extends StatelessWidget {
  const ScanTotalCard({
    super.key,
    required this.total,
    required this.currency,
    required this.krwTotal,
    required this.rate,
    required this.perHeadKrw,
    required this.onPickCurrency,
  });

  /// 결제 통화 합계.
  final double total;

  /// 결제 통화 코드.
  final String currency;

  /// 원화 합계.
  final int krwTotal;

  /// 적용 환율(원화면 null).
  final double? rate;

  /// 1인 금액(원).
  final int perHeadKrw;

  /// 통화 고르기.
  final VoidCallback onPickCurrency;

  @override
  Widget build(BuildContext context) {
    final bool isKrw = currency == CurrencyCodes.krw;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D191F28),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: Text(
                  '합계 · 추정',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              const Spacer(),
              if (!isKrw) ...<Widget>[
                GestureDetector(
                  key: const Key('scan-review-currency'),
                  onTap: onPickCurrency,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        formatMoney(total, currency),
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 11.5,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.expand_more,
                        size: 12,
                        color: Color(0xFFB0B8C1),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '→',
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ),
                ),
              ],
              Text(
                formatWon(krwTotal),
                key: const Key('scan-review-total'),
                style: AppTypography.money,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _rateCaption(rate, currency),
                  key: const Key('scan-review-rate'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              Text(
                '1인 ${formatWon(perHeadKrw)}',
                key: const Key('scan-review-per-head'),
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11,
                  color: AppColors.primaryDeep,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// `1 CNY = 195.00원 · 결제일 환율` / `원화 결제 · 환율 없음`.
  static String _rateCaption(double? rate, String currency) {
    if (rate == null) {
      return '원화 결제 · 환율 없음';
    }
    return '1 $currency = ${formatRate(rate)}원 · 결제일 환율';
  }
}

/// 결제자 · 차수 · 참여 한 줄 카드.
class ScanMetaCard extends StatelessWidget {
  const ScanMetaCard({
    super.key,
    required this.payerLabel,
    required this.roundLabel,
    required this.participantCount,
    required this.onPickPayer,
    required this.onPickRound,
  });

  /// `공금` 또는 결제자 이름.
  final String payerLabel;

  /// 차수 라벨.
  final String roundLabel;

  /// 참여 인원 수.
  final int participantCount;

  /// 결제자 고르기.
  final VoidCallback onPickPayer;

  /// 차수 고르기.
  final VoidCallback onPickRound;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D191F28),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _MetaColumn(
              label: '결제자',
              value: payerLabel,
              onTap: onPickPayer,
              key: const Key('scan-review-payer'),
            ),
          ),
          const _MetaDivider(),
          Expanded(
            child: _MetaColumn(
              label: '차수',
              value: roundLabel,
              onTap: onPickRound,
              key: const Key('scan-review-round'),
            ),
          ),
          const _MetaDivider(),
          Expanded(
            child: _MetaColumn(
              label: '참여',
              value: '$participantCount명',
              alignEnd: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaColumn extends StatelessWidget {
  const _MetaColumn({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final Widget content = Row(
      mainAxisAlignment: alignEnd
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTypography.captionSm.copyWith(
            fontSize: 11,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.captionSm.copyWith(
              fontSize: 12.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (onTap != null) ...<Widget>[
          const SizedBox(width: 2),
          const Icon(Icons.expand_more, size: 13, color: Color(0xFFB0B8C1)),
        ],
      ],
    );
    if (onTap == null) {
      return content;
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}

class _MetaDivider extends StatelessWidget {
  const _MetaDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.divider,
    );
  }
}

/// 하단 - 환율 주의 문구(외화일 때만) + `취소 / 확인 · 이 내역 추가` 두 버튼.
class ScanBottomBar extends StatelessWidget {
  const ScanBottomBar({
    super.key,
    required this.showRateNote,
    required this.onCancel,
    required this.onConfirm,
    required this.busy,
  });

  /// 환율 주의 문구를 보일지(외화 결제).
  final bool showRateNote;

  /// 취소.
  final VoidCallback onCancel;

  /// 확인(2단계 확정의 1단계).
  final VoidCallback onConfirm;

  /// 저장 중인지 - 두 버튼을 잠근다.
  final bool busy;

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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showRateNote)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline,
                      size: 11,
                      color: Color(0xFFA0812F),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '※ 환율 변동·카드 수수료로 추정치이며 실제 청구액과 다를 수 있습니다.',
                      key: const Key('scan-review-rate-note'),
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                        color: const Color(0xFFA0812F),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: <Widget>[
              SizedBox(
                width: 104,
                height: 54,
                child: OutlinedButton(
                  key: const Key('scan-review-cancel'),
                  onPressed: busy ? null : onCancel,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    key: const Key('scan-review-confirm'),
                    onPressed: busy ? null : onConfirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: AppTypography.button,
                    ),
                    child: const Text('확인 · 이 내역 추가'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
