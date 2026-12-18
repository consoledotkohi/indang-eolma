import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/engine/settlement_engine.dart';
import '../../core/platform/app_clipboard.dart';
import '../../core/models/models.dart';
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
import '../share_card/share_card_screen.dart';
import 'settlement_rate_dialog.dart';
import 'settlement_rate_section.dart';
import 'settlement_summary_card.dart';
import 'settlement_transfer_card.dart';

/// ④ 정산 결과 — 시안 `indang-design-4-settlement.png`.
///
/// 위에서부터 ① 외화 지출의 환율 방식(지출마다 3모드) ② 참여자별 정산
/// ③ 누가 누구에게(최소 송금 · 복사) ④ 총 지출·1인 평균 요약 순이다.
/// 환율 방식·절사 단위·정산 완료 상태를 바꾸면 [PartyController]로 즉시 저장하고
/// [SettlementEngine]이 다시 계산해 이 화면과 홈 카드가 같은 값으로 갱신된다.
class SettlementScreen extends StatefulWidget {
  const SettlementScreen({super.key, required this.partyId});

  /// 정산할 모임 id.
  final String partyId;

  /// 정산 결과 라우트 — 지출 타임라인(③)의 `정산 결과 보기`가 연다.
  static Route<void> route(String partyId) {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) => SettlementScreen(partyId: partyId),
    );
  }

  @override
  State<SettlementScreen> createState() => _SettlementScreenState();
}

class _SettlementScreenState extends State<SettlementScreen> {
  /// 펼쳐 둔 외화 지출 id — 처음에는 마지막 외화 지출을 펼친다(시안 ④의 `4차`).
  String? _expandedExpenseId;
  bool _pickedInitialExpense = false;

  @override
  Widget build(BuildContext context) {
    final PartyController controller = PartyScope.of(context);
    final Party? party = controller.partyById(widget.partyId);
    if (party == null) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        appBar: _SettlementTopBar(
          title: '정산 결과',
          isSettled: false,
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
    final List<Expense> foreignExpenses = <Expense>[
      for (final Expense expense in party.expenses)
        if (expense.currency != CurrencyCodes.krw) expense,
    ];
    if (!_pickedInitialExpense && foreignExpenses.isNotEmpty) {
      _pickedInitialExpense = true;
      _expandedExpenseId = foreignExpenses.last.id;
    }

    final SettlementResult? result = _calculate(party, rates);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _SettlementTopBar(
        title: '정산 결과',
        isSettled: party.isSettled,
        onBack: () => Navigator.of(context).maybePop(),
        onShare: () => _openShareCard(party),
        onToggleSettled: () => unawaited(_toggleSettled(party)),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          key: const Key('settlement-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: <Widget>[
            if (foreignExpenses.isNotEmpty)
              SettlementRateSection(
                party: party,
                result: result,
                rates: rates,
                expandedExpenseId: _expandedExpenseId,
                onSelectExpense: (String expenseId) => setState(
                  () => _expandedExpenseId = _expandedExpenseId == expenseId
                      ? null
                      : expenseId,
                ),
                onModeChange: (Expense expense, RateMode mode) =>
                    unawaited(_changeRateMode(party, expense, mode)),
                onEditRate: (Expense expense) =>
                    unawaited(_editRate(party, expense)),
              ),
            if (result == null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SettlementNoticeCard(
                  text:
                      '환율을 찾을 수 없어 정산하지 못했어요.\n'
                      '위 지출의 직접 입력에서 환율이나 카드 청구액을 넣어 주세요.',
                ),
              )
            else ...<Widget>[
              const SizedBox(height: 10),
              RepaintBoundary(
                child: SettlementParticipantsCard(party: party, result: result),
              ),
              const SizedBox(height: 10),
              RepaintBoundary(
                child: SettlementTransferCard(
                  party: party,
                  result: result,
                  onCopyTransfers: () => unawaited(
                    _copy(
                      SettlementText.transferDigest(
                        party: party,
                        result: result,
                      ),
                      '보낼 돈을 복사했어요',
                    ),
                  ),
                  onCopyAccount: party.leaderAccount == null
                      ? null
                      : () => unawaited(
                          _copy(
                            SettlementText.accountLine(party) ?? '',
                            '계좌번호를 복사했어요',
                          ),
                        ),
                  onRoundingChange: (RoundingUnit unit) =>
                      unawaited(_changeRoundingUnit(party, unit)),
                ),
              ),
              const SizedBox(height: 10),
              RepaintBoundary(
                child: SettlementSummaryCard(party: party, result: result),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: result == null
          ? null
          : SettlementBottomBar(onShare: () => _openShareCard(party)),
    );
  }

  /// 정산 계산 — 환율을 못 찾는 모임은 예외 대신 null로 돌려 화면이 안내를 띄운다.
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

  /// 환율 모드 전환 — 바꾼 즉시 저장하고 다시 계산한다.
  ///
  /// 결제일·정산일로 돌아가면 카드 청구액([Expense.krwOverride])을 지운다. 청구액이
  /// 남아 있으면 환율을 바꿔도 금액이 그대로여서 세그먼트가 거짓말을 하게 된다.
  /// 지워지는 값이 있으면 먼저 한 번 물어본다.
  Future<void> _changeRateMode(
    Party party,
    Expense expense,
    RateMode mode,
  ) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    if (mode == RateMode.manual) {
      await _editRate(party, expense);
      return;
    }
    if (expense.rateMode == mode && expense.krwOverride == null) {
      return;
    }

    if (expense.krwOverride != null) {
      final bool? confirmed = await _confirmDropCharge(expense, mode);
      if (confirmed != true) {
        return;
      }
    }

    await controller.replaceExpense(
      party: party,
      expense: expense.copyWith(rateMode: mode, clearKrwOverride: true),
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${_shortTitle(expense)}을 ${mode.label} 환율로 다시 계산했어요'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<bool?> _confirmDropCharge(Expense expense, RateMode mode) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('청구액을 지울까요?', style: AppTypography.title),
        content: Text(
          '${formatWon(expense.krwOverride ?? 0)}으로 넣어 둔 카드 청구액을 지우고 '
          '${mode.label} 환율로 다시 계산합니다.',
          style: AppTypography.body.copyWith(color: AppColors.textSecondary),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('fx-drop-charge-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('다시 계산'),
          ),
        ],
      ),
    );
  }

  /// 환율·청구액 직접 입력 — 값을 넣으면 `직접 입력` 모드로 저장한다.
  Future<void> _editRate(Party party, Expense expense) async {
    final PartyController controller = PartyScope.of(context);
    final RateEdit? edit = await RateDialog.show(
      context,
      expense: expense,
      party: party,
    );
    if (edit == null) {
      return;
    }
    await controller.replaceExpense(
      party: party,
      expense: expense.copyWith(
        rateMode: RateMode.manual,
        exchangeRate: edit.rate,
        clearKrwOverride: edit.charge == null,
        krwOverride: edit.charge,
      ),
    );
  }

  /// 절사 단위 전환 — 저장하고 즉시 다시 계산한다.
  Future<void> _changeRoundingUnit(Party party, RoundingUnit unit) async {
    if (party.roundingUnit == unit) {
      return;
    }
    final PartyController controller = PartyScope.of(context);
    await controller.saveParty(party.copyWith(roundingUnit: unit));
  }

  /// 정산 완료 ↔ 진행 중.
  Future<void> _toggleSettled(Party party) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool next = !party.isSettled;
    await controller.setSettled(party: party, settled: next);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            next
                ? '${party.title}을 정산 완료로 옮겼어요'
                : '${party.title}을 진행 중으로 되돌렸어요',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _openShareCard(Party party) {
    Navigator.of(context).push(ShareCardScreen.route(party.id));
  }

  /// 클립보드 복사 + 스낵바.
  ///
  /// 토스 미니앱 빌드에서는 토스 SDK 클립보드 권한 흐름을 먼저 타고, 못 쓰면 기본
  /// 클립보드로 넘어간다([copyTextToClipboard]). 복사가 끝나야 스낵바를 띄운다.
  Future<void> _copy(String text, String message) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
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
          content: Text(copied ? message : '복사하지 못했어요 · 길게 눌러 직접 복사해 주세요'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// 스낵바에 쓰는 짧은 이름 — `4차 마사지`.
  String _shortTitle(Expense expense) {
    final String round = (expense.roundLabel ?? '').trim();
    return round.isEmpty ? expense.title : '$round ${expense.title}';
  }
}

// ── 상단 바 ──────────────────────────────────────────────────────────

class _SettlementTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _SettlementTopBar({
    required this.title,
    required this.isSettled,
    required this.onBack,
    this.onShare,
    this.onToggleSettled,
  });

  final String title;
  final bool isSettled;
  final VoidCallback onBack;
  final VoidCallback? onShare;
  final VoidCallback? onToggleSettled;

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
            Text(title, style: AppTypography.titleSm),
            if (isSettled) ...<Widget>[
              const SizedBox(width: 8),
              const StatusBadge(label: '완료', tone: BadgeTone.green),
            ],
            const Spacer(),
            if (onShare != null)
              TextButton(
                key: const Key('settlement-share'),
                onPressed: onShare,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: AppTypography.label.copyWith(
                    fontSize: 15,
                    color: AppColors.primary,
                  ),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('공유'),
              ),
            if (onToggleSettled != null)
              PopupMenuButton<String>(
                key: const Key('settlement-menu'),
                tooltip: '정산 메뉴',
                color: AppColors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                icon: const Icon(
                  Icons.more_horiz,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
                onSelected: (String value) {
                  if (value == 'settle') {
                    onToggleSettled?.call();
                  }
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    key: const Key('settlement-toggle-settle'),
                    value: 'settle',
                    child: Text(
                      isSettled ? '진행 중으로 되돌리기' : '정산 완료 처리',
                      style: AppTypography.bodyStrong,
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
