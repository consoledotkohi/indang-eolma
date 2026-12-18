import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/settlement_engine.dart';
import '../../core/models/models.dart';
import '../../core/platform/app_clipboard.dart';
import '../../core/share/settlement_share_content.dart';
import '../../core/share/settlement_share_scope.dart';
import '../../core/share/settlement_sharer.dart';
import '../../core/state/party_controller.dart';
import '../../core/state/party_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/toss/toss_bridge_scope.dart';
import '../../core/utils/exchange_rates.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/settlement_text.dart';
import '../../core/widgets/status_badge.dart';
import '../../platform/app_platform_scope.dart';
import 'receipt_png.dart';
import 'receipt_storage.dart';

/// ⑤ 공유 미리보기 — 시안 `indang-design-5-share-card.png`.
///
/// 영수증 종이 카드를 [RepaintBoundary]로 감싸 두고, `이미지 저장`을 누르면 그 영역만
/// 고해상도 PNG로 구워 앱 Documents 폴더에 둔다([captureBoundaryPng]).
///
/// `카카오톡으로 공유`는 카카오 SDK(`ShareClient.shareDefault` + 피드 템플릿)로 같은
/// 내용을 카드 한 장으로 보낸다. 카톡이 없거나 브라우저가 못 열면 조용히 실패하지 않고
/// [ShareOutcome]에 맞는 안내 시트를 띄워 문구 복사·이미지 저장으로 넘겨 준다.
/// 공유 구현은 [SettlementShareScope]로 내려와, 테스트는 가짜 구현을 꽂아 확인한다.
class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key, required this.partyId});

  /// 영수증을 만들 모임 id.
  final String partyId;

  /// 공유 미리보기 라우트 — ④의 `공유`·`공유 영수증 만들기`가 연다.
  static Route<void> route(String partyId) {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) => ShareCardScreen(partyId: partyId),
    );
  }

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  /// 영수증 종이 영역 — PNG로 구울 경계.
  final GlobalKey _receiptKey = GlobalKey(debugLabel: 'share-receipt');

  bool _saving = false;

  /// 카카오톡 공유를 준비하는 동안 버튼을 잠근다(연타로 카톡이 두 번 열리지 않게).
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final PartyController controller = PartyScope.of(context);
    final bool isToss = AppPlatformScope.of(context).isToss;
    final Party? party = controller.partyById(widget.partyId);
    if (party == null) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        appBar: _ShareTopBar(
          isToss: isToss,
          onBack: () => Navigator.of(context).maybePop(),
        ),
        body: Center(
          child: Text(
            '모임을 찾을 수 없습니다',
            style: AppTypography.body.copyWith(color: AppColors.textTertiary),
          ),
        ),
      );
    }

    final Map<String, double> rates = ExchangeRates.forParty(party);
    final SettlementResult? result = _calculate(party, rates);
    final DateTime settledOn = party.settledAt ?? DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.bg,
      extendBodyBehindAppBar: false,
      appBar: _ShareTopBar(
        isToss: isToss,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: Stack(
        children: <Widget>[
          const _ReceiptBackdrop(),
          SafeArea(
            top: false,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 2, 22, 8),
                    children: <Widget>[
                      const _PreviewCaption(),
                      if (result == null)
                        _NoticeCard(
                          text:
                              '환율을 찾을 수 없어 영수증을 만들지 못했어요.\n'
                              '정산 결과에서 환율이나 카드 청구액을 먼저 넣어 주세요.',
                        )
                      else ...<Widget>[
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 322),
                            child: RepaintBoundary(
                              key: _receiptKey,
                              child: ReceiptCard(
                                key: const Key('share-receipt-card'),
                                party: party,
                                result: result,
                                rates: rates,
                                settledOn: settledOn,
                                onEditAccount: () =>
                                    unawaited(_editAccount(party)),
                              ),
                            ),
                          ),
                        ),
                        _ShareTip(isToss: isToss),
                      ],
                    ],
                  ),
                ),
                if (result != null)
                  _ShareButtons(
                    saving: _saving,
                    sharing: _sharing,
                    isToss: isToss,
                    onShareKakao: () => unawaited(
                      _shareToKakao(party, result, rates, settledOn),
                    ),
                    onSaveImage: () => unawaited(_saveImage(party, settledOn)),
                    onCopyText: () =>
                        unawaited(_copyText(party, result, rates, settledOn)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  SettlementResult? _calculate(Party party, Map<String, double> rates) {
    try {
      return SettlementEngine.calculate(
        party: party,
        paymentRates: rates,
        settlementRates: rates,
      );
    } on StateError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  /// 정산 카드를 카카오톡으로 보낸다 — 성공하면 안내, 실패하면 fallback 시트.
  Future<void> _shareToKakao(
    Party party,
    SettlementResult result,
    Map<String, double> rates,
    DateTime settledOn,
  ) async {
    if (_sharing) {
      return;
    }
    setState(() => _sharing = true);
    final SettlementSharer sharer = SettlementShareScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool isToss = AppPlatformScope.of(context).isToss;
    final SettlementShareContent content =
        SettlementShareContent.fromSettlement(
          party: party,
          result: result,
          settledOn: settledOn,
        );

    ShareOutcome outcome;
    try {
      outcome = await sharer.share(content);
    } on Object {
      outcome = ShareOutcome.failed;
    }
    if (!mounted) {
      return;
    }
    setState(() => _sharing = false);

    if (outcome == ShareOutcome.shared) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(isToss ? '공유 창을 열었어요' : '카카오톡 공유 창을 열었어요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final _FallbackAction? action = await _ShareFallbackSheet.show(
      context,
      outcome,
      isToss: isToss,
    );
    if (action == null || !mounted) {
      return;
    }
    switch (action) {
      case _FallbackAction.copyText:
        await _copyText(party, result, rates, settledOn);
      case _FallbackAction.saveImage:
        await _saveImage(party, settledOn);
    }
  }

  /// 영수증 영역을 PNG로 구워 앱 폴더에 저장한다.
  Future<void> _saveImage(Party party, DateTime settledOn) async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final Uint8List bytes = await captureBoundaryPng(_receiptKey);
      final String path = await saveReceiptPng(
        bytes,
        fileName: receiptFileName(title: party.title, date: settledOn),
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(savedMessage(path, settledOn)),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } on Object {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('이미지를 저장하지 못했어요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  /// 영수증 전문을 클립보드로 — 카톡 입력창에 그대로 붙인다.
  Future<void> _copyText(
    Party party,
    SettlementResult result,
    Map<String, double> rates,
    DateTime settledOn,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String text = SettlementText.receipt(
      party: party,
      result: result,
      rates: rates,
      settledOn: settledOn,
    );
    final bool copied = await copyTextToClipboard(
      text,
      platform: AppPlatformScope.of(context),
      bridge: TossBridgeScope.maybeOf(context),
    );
    if (!mounted) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            copied ? '정산 문구를 복사했어요' : '복사하지 못했어요 · 길게 눌러 직접 복사해 주세요',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// 총무 계좌 표시·편집 — 영수증 안의 계좌 줄을 누르면 열린다.
  Future<void> _editAccount(Party party) async {
    final PartyController controller = PartyScope.of(context);
    final _AccountDraft? draft = await _AccountSheet.show(context, party);
    if (draft == null) {
      return;
    }
    await controller.setLeaderAccount(party: party, account: draft.account);
  }
}

// ── 상단 바 · 배경 ───────────────────────────────────────────────────

class _ShareTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _ShareTopBar({required this.isToss, required this.onBack});

  /// 토스 미니앱 빌드 — 카톡 공유 대신 토스 공유 시트를 쓴다.
  final bool isToss;

  final VoidCallback onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: <Widget>[
            IconButton(
              onPressed: onBack,
              tooltip: '뒤로',
              icon: const Icon(
                Icons.chevron_left,
                size: 24,
                color: AppColors.textPrimary,
              ),
            ),
            Text('공유 미리보기', style: AppTypography.titleSm),
            const Spacer(),
            StatusBadge(
              label: isToss ? '토스 공유' : '카톡 공유',
              tone: BadgeTone.grey,
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// 시안 ⑤의 옅은 파랑·노랑 방사형 배경.
class _ReceiptBackdrop extends StatelessWidget {
  const _ReceiptBackdrop();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: <Widget>[
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.55, -0.85),
                radius: 0.62,
                colors: <Color>[Color(0xFFE7F1FF), Color(0x00E7F1FF)],
                stops: <double>[0, 0.7],
              ),
            ),
          ),
          Align(
            alignment: const Alignment(-1, 0.1),
            child: FractionallySizedBox(
              widthFactor: 0.6,
              heightFactor: 0.4,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    colors: <Color>[Color(0xFFFFF6E2), Color(0x00FFF6E2)],
                    stops: <double>[0, 0.7],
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

class _PreviewCaption extends StatelessWidget {
  const _PreviewCaption();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(
            Icons.visibility_outlined,
            size: 12,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 6),
          Text(
            '받는 사람에게 이렇게 보여요',
            style: AppTypography.captionSm.copyWith(
              fontSize: 11,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

// ── 영수증 종이 ──────────────────────────────────────────────────────

/// 영수증 카드 — 하단 톱니 절취선이 있는 흰 종이.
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
      painter: const _TornPaperPainter(),
      child: ClipPath(
        clipper: const _TornPaperClipper(),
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
              child: _DashedCutLine(),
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
                    child: _DottedLine(),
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

// ── 절취선 그리기 ────────────────────────────────────────────────────

/// 종이 아래 톱니 절취선 — 시안 ⑤의 clip-path(8칸 · 9px)를 Path로 옮긴 것.
Path receiptPath(
  Size size, {
  double radius = 8,
  double depth = 9,
  int teeth = 8,
}) {
  final double w = size.width;
  final double h = size.height;
  final Path path = Path()
    ..moveTo(0, radius)
    ..quadraticBezierTo(0, 0, radius, 0)
    ..lineTo(w - radius, 0)
    ..quadraticBezierTo(w, 0, w, radius)
    ..lineTo(w, h - depth);
  final double step = w / teeth;
  for (int i = 0; i < teeth; i++) {
    final double right = w - step * i;
    final double left = w - step * (i + 1);
    path
      ..lineTo((right + left) / 2, h)
      ..lineTo(left, h - depth);
  }
  return path..close();
}

class _TornPaperPainter extends CustomPainter {
  const _TornPaperPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = receiptPath(size);
    // 종이 아래로 번지는 부드러운 그림자 — 톱니 모양을 그대로 따라간다.
    final Paint shadow = Paint()
      ..color = const Color(0x1F191F28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas
      ..drawPath(path.shift(const Offset(0, 3)), shadow)
      ..drawPath(path, Paint()..color = AppColors.card);
  }

  @override
  bool shouldRepaint(covariant _TornPaperPainter oldDelegate) => false;
}

class _TornPaperClipper extends CustomClipper<Path> {
  const _TornPaperClipper();

  @override
  Path getClip(Size size) => receiptPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// 카드 폭 전체를 가로지르는 점선 절취선.
class _DashedCutLine extends StatelessWidget {
  const _DashedCutLine();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return CustomPaint(
            size: Size(constraints.maxWidth, 1),
            painter: const _DashPainter(
              color: Color(0xFFDFE4EA),
              dash: 4,
              gap: 4,
            ),
          );
        },
      ),
    );
  }
}

/// 항목과 금액 사이를 잇는 점선.
class _DottedLine extends StatelessWidget {
  const _DottedLine();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1,
      child: CustomPaint(
        painter: _DashPainter(color: Color(0xFFE6EAEE), dash: 3, gap: 3),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter({
    required this.color,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset((x + dash).clamp(0, size.width), size.height / 2),
        paint,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dash != dash ||
      oldDelegate.gap != gap;
}

// ── 하단 버튼 ────────────────────────────────────────────────────────

class _ShareTip extends StatelessWidget {
  const _ShareTip({required this.isToss});

  /// 토스 미니앱 빌드 — 카톡 대신 토스 공유 시트를 쓴다.
  final bool isToss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(
            Icons.info_outline,
            size: 12,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              isToss
                  ? '공유하기로 보내거나, 이미지를 저장해 붙여 넣을 수 있어요'
                  : '카톡으로 바로 보내거나, 이미지를 저장해 붙여 넣을 수 있어요',
              style: AppTypography.captionSm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareButtons extends StatelessWidget {
  const _ShareButtons({
    required this.saving,
    required this.sharing,
    required this.isToss,
    required this.onShareKakao,
    required this.onSaveImage,
    required this.onCopyText,
  });

  final bool saving;
  final bool sharing;

  /// 토스 미니앱 빌드 — 공유 버튼 문구·색을 토스 공유 시트에 맞춘다.
  final bool isToss;

  final VoidCallback onShareKakao;
  final VoidCallback onSaveImage;
  final VoidCallback onCopyText;

  /// 카톡 공유 버튼 색 — 카카오 브랜드 노랑(검정 글자).
  static const Color _kakaoYellow = Color(0xFFFEE500);
  static const Color _kakaoInk = Color(0xFF191600);

  @override
  Widget build(BuildContext context) {
    final bool busy = saving || sharing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                key: const Key('share-kakao'),
                onPressed: busy ? null : onShareKakao,
                style: FilledButton.styleFrom(
                  // 토스 빌드는 카카오 브랜드 노랑 대신 앱 기본 파랑을 쓴다.
                  backgroundColor: isToss ? AppColors.primary : _kakaoYellow,
                  foregroundColor: isToss ? Colors.white : _kakaoInk,
                  disabledBackgroundColor: isToss
                      ? const Color(0xFFBBD5FB)
                      : const Color(0xFFFFF3A8),
                  disabledForegroundColor: isToss
                      ? const Color(0xCCFFFFFF)
                      : const Color(0x99191600),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 15.5),
                ),
                icon: Icon(
                  isToss ? Icons.ios_share_rounded : Icons.chat_bubble_rounded,
                  size: 18,
                ),
                label: Text(
                  isToss
                      ? (sharing ? '공유 창 여는 중' : '공유하기')
                      : (sharing ? '카카오톡 여는 중' : '카카오톡으로 공유'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const Key('share-save-image'),
                      onPressed: busy ? null : onSaveImage,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        backgroundColor: AppColors.card,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTypography.button.copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                      icon: const Icon(Icons.image_outlined, size: 17),
                      label: Text(saving ? '만드는 중' : '이미지 저장'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const Key('share-copy-text'),
                      onPressed: busy ? null : onCopyText,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        backgroundColor: AppColors.card,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTypography.button.copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                      icon: const Icon(Icons.content_copy, size: 15),
                      label: const Text('문구 복사'),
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

// ── 카톡 공유가 안 될 때 ───────────────────────────────────────────

/// fallback 시트에서 고른 다음 동작.
enum _FallbackAction { copyText, saveImage }

/// 카톡 공유를 열지 못했을 때 띄우는 안내 — 이유별 문구와 다른 길(문구 복사·이미지).
class _ShareFallbackSheet extends StatelessWidget {
  const _ShareFallbackSheet({required this.outcome, required this.isToss});

  final ShareOutcome outcome;

  /// 토스 미니앱 빌드 — "브라우저" 대신 토스 공유 창 기준 안내를 쓴다.
  final bool isToss;

  static Future<_FallbackAction?> show(
    BuildContext context,
    ShareOutcome outcome, {
    required bool isToss,
  }) {
    return showModalBottomSheet<_FallbackAction>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) =>
          _ShareFallbackSheet(outcome: outcome, isToss: isToss),
    );
  }

  String get _title => switch (outcome) {
    ShareOutcome.notInstalled => '카카오톡이 설치되어 있지 않아요',
    ShareOutcome.unsupported =>
      isToss ? '지금은 공유 창을 열 수 없어요' : '이 브라우저에서는 카톡 공유가 안 열려요',
    ShareOutcome.failed when isToss => '공유 창을 열지 못했어요',
    _ => '카카오톡 공유를 열지 못했어요',
  };

  String get _body => switch (outcome) {
    ShareOutcome.notInstalled =>
      '카카오톡을 설치한 뒤 다시 눌러 주세요.\n지금은 아래 방법으로도 보낼 수 있어요.',
    ShareOutcome.unsupported =>
      isToss
          ? '아래 방법으로 문구를 복사하거나 이미지로 저장해 보내 주세요.'
          : '휴대폰 카카오톡에서 열거나, 문구를 복사해 방에 붙여 넣어 주세요.',
    _ => '잠시 뒤 다시 눌러 보세요.\n아래 방법으로도 보낼 수 있어요.',
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
        child: Column(
          key: const Key('share-fallback'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppColors.chipBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chat_bubble_rounded,
                    size: 17,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(_title, style: AppTypography.titleSm)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _body,
              style: AppTypography.captionSm.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                key: const Key('share-fallback-copy'),
                onPressed: () =>
                    Navigator.of(context).pop(_FallbackAction.copyText),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 14.5),
                ),
                icon: const Icon(Icons.content_copy, size: 16),
                label: const Text('정산 문구 복사'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const Key('share-fallback-save'),
                onPressed: () =>
                    Navigator.of(context).pop(_FallbackAction.saveImage),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  backgroundColor: AppColors.chipBg,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 14),
                ),
                icon: const Icon(Icons.image_outlined, size: 17),
                label: const Text('이미지 저장'),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 44,
              child: TextButton(
                key: const Key('share-fallback-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  '닫기',
                  style: AppTypography.label.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.text});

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

// ── 총무 계좌 편집 ───────────────────────────────────────────────────

/// 계좌 편집 결과 — null이면 취소, `account: null`이면 계좌 지우기.
class _AccountDraft {
  const _AccountDraft(this.account);

  final Account? account;
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({required this.party});

  final Party party;

  static Future<_AccountDraft?> show(BuildContext context, Party party) {
    return showModalBottomSheet<_AccountDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => _AccountSheet(party: party),
    );
  }

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final TextEditingController _bank = TextEditingController(
    text: widget.party.leaderAccount?.bankName ?? '',
  );
  late final TextEditingController _number = TextEditingController(
    text: widget.party.leaderAccount?.accountNumber ?? '',
  );
  late final TextEditingController _holder = TextEditingController(
    text:
        widget.party.leaderAccount?.holderName ??
        (widget.party.leader?.name ?? ''),
  );
  String? _error;

  @override
  void dispose() {
    _bank.dispose();
    _number.dispose();
    _holder.dispose();
    super.dispose();
  }

  void _save() {
    final String bank = _bank.text.trim();
    final String number = _number.text.trim();
    if (bank.isEmpty || number.isEmpty) {
      setState(() => _error = '은행과 계좌번호를 넣어 주세요');
      return;
    }
    final String holder = _holder.text.trim();
    Navigator.of(context).pop(
      _AccountDraft(
        Account(
          bankName: bank,
          accountNumber: number,
          holderName: holder.isEmpty ? null : holder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('총무 계좌', style: AppTypography.title),
            const SizedBox(height: 4),
            Text(
              '영수증 아래에 표시되고, 보낼 돈을 받을 계좌로 쓰여요',
              style: AppTypography.captionSm.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('share-account-bank'),
              controller: _bank,
              style: AppTypography.body,
              decoration: const InputDecoration(hintText: '은행 (예: 신한은행)'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('share-account-number'),
              controller: _number,
              keyboardType: TextInputType.number,
              style: AppTypography.body,
              decoration: const InputDecoration(hintText: '계좌번호'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('share-account-holder'),
              controller: _holder,
              style: AppTypography.body,
              decoration: const InputDecoration(hintText: '예금주'),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: AppTypography.captionSm.copyWith(color: AppColors.red),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                key: const Key('share-account-save'),
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button,
                ),
                child: const Text('계좌 저장'),
              ),
            ),
            if (widget.party.leaderAccount != null) ...<Widget>[
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  key: const Key('share-account-clear'),
                  onPressed: () =>
                      Navigator.of(context).pop(const _AccountDraft(null)),
                  child: Text(
                    '계좌 지우기',
                    style: AppTypography.label.copyWith(color: AppColors.red),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
