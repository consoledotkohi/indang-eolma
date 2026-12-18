import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/settlement_text.dart';
import 'receipt_paper.dart';

// ── 영수증 종이 ──────────────────────────────────────────────────────

/// 영수증 카드 - 하단 톱니 절취선이 있는 흰 종이.
///
/// 위젯 트리만으로 이뤄져 있어 [RepaintBoundary]로 감싸면 그대로 PNG가 된다
/// (`onEditAccount`는 캡처에 영향을 주지 않는 탭 영역).
class ReceiptCard extends StatelessWidget {
  const ReceiptCard({
    super.key,
    required this.party,
    required this.result,
    required this.rates,
    required this.settledOn,
    this.onEditAccount,
  });

  final Party party;
  final SettlementResult result;
  final Map<String, double> rates;
  final DateTime settledOn;
  final VoidCallback? onEditAccount;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const TornPaperPainter(),
      child: ClipPath(
        clipper: const TornPaperClipper(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // 상단 4px 그라데이션 바
            Container(
              height: 4,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[AppColors.primary, Color(0xFF5FA9FF)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(21, 16, 21, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _ReceiptHeader(),
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      party.title,
                      key: const Key('share-title'),
                      style: AppTypography.title.copyWith(
                        fontSize: 19,
                        height: 1.25,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${formatDotDate(settledOn)} 정산 · '
                      '${party.memberCount}명 · 지출 ${party.expenses.length}개',
                      key: const Key('share-meta'),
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
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: DashedCutLine(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(21, 0, 21, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _ReceiptRoundRows(party: party, result: result),
                  _ReceiptTotal(result: result),
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 7),
                    child: Text(
                      '참여자별 정산',
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.38,
                        color: const Color(0xFF9AA3AE),
                      ),
                    ),
                  ),
                  _ReceiptPeople(party: party, result: result),
                  if (result.transfers.isNotEmpty)
                    _ReceiptTransfers(party: party, result: result),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      SettlementText.receiptRateNote(
                        party: party,
                        result: result,
                        rates: rates,
                      ),
                      key: const Key('share-rate-note'),
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                        color: const Color(0xFFA6AEB8),
                      ),
                    ),
                  ),
                  _ReceiptAccount(party: party, onTap: onEditAccount),
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: _ReceiptMark(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptHeader extends StatelessWidget {
  const _ReceiptHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SvgPicture.asset(
          'assets/icons/coin_character.svg',
          width: 26,
          height: 26,
        ),
        const SizedBox(width: 7),
        Text(
          '[인당얼마]',
          style: AppTypography.captionSm.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.52,
            color: AppColors.primaryDeep,
          ),
        ),
        const Spacer(),
        Text(
          '정산 영수증',
          style: AppTypography.captionSm.copyWith(
            fontSize: 9.5,
            color: const Color(0xFFA7AFB8),
          ),
        ),
      ],
    );
  }
}

class _ReceiptRoundRows extends StatelessWidget {
  const _ReceiptRoundRows({required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (final Expense expense in party.expenses)
          Padding(
            padding: const EdgeInsets.only(bottom: 7.5),
            child: Row(
              children: <Widget>[
                if ((expense.roundLabel ?? '').trim().isNotEmpty) ...<Widget>[
                  _ReceiptRoundBadge(label: expense.roundLabel!.trim()),
                  const SizedBox(width: 6),
                ],
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: Text(
                    expense.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: DottedLine(),
                  ),
                ),
                Text(
                  formatThousands(result.krwOfExpense(expense.id) ?? 0),
                  key: Key('share-round-amount-${expense.id}'),
                  style: AppTypography.numeric(
                    AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReceiptRoundBadge extends StatelessWidget {
  const _ReceiptRoundBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
      decoration: BoxDecoration(
        color: AppColors.chipBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: AppTypography.captionSm.copyWith(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF7C8896),
        ),
      ),
    );
  }
}

class _ReceiptTotal extends StatelessWidget {
  const _ReceiptTotal({required this.result});

  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.textPrimary, width: 1.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(
            '총 지출',
            style: AppTypography.captionSm.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Text(
            formatWon(result.totalSpentKrw),
            key: const Key('share-total'),
            style: AppTypography.numeric(
              AppTypography.moneyLarge.copyWith(fontSize: 22),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptPeople extends StatelessWidget {
  const _ReceiptPeople({required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (final MemberBalance balance in result.balances)
          Padding(
            padding: const EdgeInsets.only(bottom: 7.5),
            child: Row(
              children: <Widget>[
                _ReceiptAvatar(
                  label: party.memberById(balance.memberId)?.initial ?? '?',
                  highlighted:
                      party.memberById(balance.memberId)?.isLeader == true,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    SettlementText.memberNameWithRole(party, balance.memberId),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (!balance.isSettled) ...<Widget>[
                  Text(
                    balance.isReceiving ? '받음' : '보냄',
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  formatWon(balance.netKrw.abs()),
                  key: Key('share-balance-${balance.memberId}'),
                  style: AppTypography.numeric(
                    AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: balance.isReceiving
                          ? AppColors.primary
                          : (balance.isSending
                                ? AppColors.red
                                : AppColors.greenDeep),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReceiptAvatar extends StatelessWidget {
  const _ReceiptAvatar({required this.label, required this.highlighted});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primary : const Color(0xFFEFF3F8),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppTypography.captionSm.copyWith(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: highlighted ? Colors.white : const Color(0xFF5A6573),
        ),
      ),
    );
  }
}

class _ReceiptTransfers extends StatelessWidget {
  const _ReceiptTransfers({required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: <Widget>[
          for (final Transfer transfer in result.transfers)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: <Widget>[
                  Text(
                    SettlementText.memberName(party, transfer.fromMemberId),
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5),
                    child: Text(
                      '→',
                      style: TextStyle(fontSize: 9, color: Color(0xFFA9B2BC)),
                    ),
                  ),
                  Text(
                    SettlementText.memberName(party, transfer.toMemberId),
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatWon(transfer.amountKrw),
                    key: Key(
                      'share-transfer-${transfer.fromMemberId}-'
                      '${transfer.toMemberId}',
                    ),
                    style: AppTypography.numeric(
                      AppTypography.captionSm.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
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

class _ReceiptAccount extends StatelessWidget {
  const _ReceiptAccount({required this.party, required this.onTap});

  final Party party;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String? account = SettlementText.accountLine(party);
    return InkWell(
      key: const Key('share-edit-account'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          children: <Widget>[
            Icon(
              account == null ? Icons.add : Icons.credit_card,
              size: 11,
              color: const Color(0xFF5A6573),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                account ?? '총무 계좌 추가',
                key: const Key('share-account'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.numeric(
                  AppTypography.captionSm.copyWith(
                    fontSize: 9.5,
                    color: account == null
                        ? AppColors.textTertiary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const Icon(Icons.edit_outlined, size: 11, color: Color(0xFFB0B8C1)),
          ],
        ),
      ),
    );
  }
}

class _ReceiptMark extends StatelessWidget {
  const _ReceiptMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        SvgPicture.asset(
          'assets/icons/receipt_character.svg',
          width: 15,
          height: 17,
        ),
        const SizedBox(width: 5),
        Text(
          '인당얼마로 정산했어요',
          style: AppTypography.captionSm.copyWith(
            fontSize: 9.5,
            color: const Color(0xFFB3BAC2),
          ),
        ),
      ],
    );
  }
}
