import 'dart:async';
import 'dart:typed_data';

export 'receipt_card.dart' show ReceiptCard;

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
import '../../core/utils/settlement_text.dart';
import '../../core/widgets/status_badge.dart';
import '../../platform/app_platform_scope.dart';
import 'receipt_png.dart';
import 'receipt_storage.dart';
import 'account_sheet.dart';
import 'receipt_card.dart';
import 'share_actions.dart';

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
                        ShareNoticeCard(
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
                        ShareTip(isToss: isToss),
                      ],
                    ],
                  ),
                ),
                if (result != null)
                  ShareButtons(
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

    final ShareFallbackAction? action = await ShareFallbackSheet.show(
      context,
      outcome,
      isToss: isToss,
    );
    if (action == null || !mounted) {
      return;
    }
    switch (action) {
      case ShareFallbackAction.copyText:
        await _copyText(party, result, rates, settledOn);
      case ShareFallbackAction.saveImage:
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
    final AccountDraft? draft = await AccountSheet.show(context, party);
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
