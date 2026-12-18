import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/engine/settlement_engine.dart';
import '../../core/platform/app_clipboard.dart';
import '../../core/models/models.dart';
import '../../core/state/party_controller.dart';
import '../../core/state/party_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/toss/toss_bridge_scope.dart';
import '../../core/utils/exchange_rates.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/settlement_text.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/status_badge.dart';
import '../../platform/app_platform_scope.dart';
import '../share_card/share_card_screen.dart';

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
              _RateSection(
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
                child: _NoticeCard(
                  text:
                      '환율을 찾을 수 없어 정산하지 못했어요.\n'
                      '위 지출의 직접 입력에서 환율이나 카드 청구액을 넣어 주세요.',
                ),
              )
            else ...<Widget>[
              const SizedBox(height: 10),
              _ParticipantsCard(party: party, result: result),
              const SizedBox(height: 10),
              _TransferCard(
                party: party,
                result: result,
                onCopyTransfers: () => unawaited(
                  _copy(
                    SettlementText.transferDigest(party: party, result: result),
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
              const SizedBox(height: 10),
              _SummaryCard(party: party, result: result),
            ],
          ],
        ),
      ),
      bottomNavigationBar: result == null
          ? null
          : _SettlementBottomBar(onShare: () => _openShareCard(party)),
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
    final _RateEdit? edit = await _RateDialog.show(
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

// ── ① 환율 3모드 ─────────────────────────────────────────────────────

/// 외화 지출 카드 묶음 — 지출마다 환율 방식을 따로 고른다.
class _RateSection extends StatelessWidget {
  const _RateSection({
    required this.party,
    required this.result,
    required this.rates,
    required this.expandedExpenseId,
    required this.onSelectExpense,
    required this.onModeChange,
    required this.onEditRate,
  });

  final Party party;
  final SettlementResult? result;
  final Map<String, double> rates;
  final String? expandedExpenseId;
  final ValueChanged<String> onSelectExpense;
  final void Function(Expense expense, RateMode mode) onModeChange;
  final ValueChanged<Expense> onEditRate;

  @override
  Widget build(BuildContext context) {
    final List<Expense> foreign = <Expense>[
      for (final Expense expense in party.expenses)
        if (expense.currency != CurrencyCodes.krw) expense,
    ];

    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '환율 방식',
                style: AppTypography.titleSm.copyWith(fontSize: 13.5),
              ),
              const SizedBox(width: 5),
              Text(
                '· 지출마다 따로',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          for (final Expense expense in foreign) ...<Widget>[
            const SizedBox(height: 10),
            _FxExpenseBlock(
              key: Key('fx-card-${expense.id}'),
              expense: expense,
              krwAmount: result?.krwOfExpense(expense.id),
              estimated: result?.isEstimatedExpense(expense.id) ?? false,
              rate: SettlementEngine.resolveRate(
                expense: expense,
                party: party,
                paymentRates: rates,
                settlementRates: rates,
              ),
              fallbackDate: party.createdAt,
              expanded: expandedExpenseId == expense.id,
              onTapHeader: () => onSelectExpense(expense.id),
              onModeChange: (RateMode mode) => onModeChange(expense, mode),
              onEditRate: () => onEditRate(expense),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// 외화 지출 1건 — 접혀 있으면 한 줄, 펼치면 3모드 세그먼트와 환율 상자.
class _FxExpenseBlock extends StatelessWidget {
  const _FxExpenseBlock({
    super.key,
    required this.expense,
    required this.krwAmount,
    required this.estimated,
    required this.rate,
    required this.fallbackDate,
    required this.expanded,
    required this.onTapHeader,
    required this.onModeChange,
    required this.onEditRate,
  });

  final Expense expense;
  final int? krwAmount;
  final bool estimated;
  final double? rate;

  /// 결제일이 없는 지출의 환율 라벨에 쓰는 날짜(모임 만든 날).
  final DateTime fallbackDate;
  final bool expanded;
  final VoidCallback onTapHeader;
  final ValueChanged<RateMode> onModeChange;
  final VoidCallback onEditRate;

  @override
  Widget build(BuildContext context) {
    final bool hasCharge = expense.krwOverride != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          onTap: onTapHeader,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: expanded ? 2 : 7),
            child: Row(
              children: <Widget>[
                _RoundBadge(label: expense.roundLabel),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    expense.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyStrong.copyWith(fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  formatMoney(expense.originalAmount, expense.currency),
                  style: AppTypography.numeric(
                    AppTypography.captionSm.copyWith(
                      fontSize: 12,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
                if (!expanded) ...<Widget>[
                  const SizedBox(width: 8),
                  if (estimated)
                    _EstimateTag(key: Key('fx-tag-${expense.id}'))
                  else if (hasCharge)
                    _ChargeTag(key: Key('fx-tag-${expense.id}')),
                  const SizedBox(width: 6),
                  Text(
                    krwAmount == null ? '—' : formatWon(krwAmount!),
                    key: Key('fx-amount-${expense.id}'),
                    style: AppTypography.numeric(
                      AppTypography.bodyStrong.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (expanded) ...<Widget>[
          const SizedBox(height: 8),
          _ModeSegment(
            expenseId: expense.id,
            mode: expense.rateMode,
            onSelect: onModeChange,
          ),
          const SizedBox(height: 9),
          _RateBox(
            expense: expense,
            krwAmount: krwAmount,
            estimated: estimated,
            hasCharge: hasCharge,
            rate: rate,
            fallbackDate: fallbackDate,
            onTap: onEditRate,
          ),
          if (estimated)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline,
                      size: 12,
                      color: Color(0xFFE0A21E),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '환율 변동·카드 수수료로 추정치이며 실제 청구액과 다를 수 있습니다.',
                      key: Key('fx-est-note-${expense.id}'),
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFA0812F),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// `결제일 환율 | 정산일 환율 | 직접 입력` 3모드 세그먼트.
class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.expenseId,
    required this.mode,
    required this.onSelect,
  });

  final String expenseId;
  final RateMode mode;
  final ValueChanged<RateMode> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          _ModeItem(
            key: Key('fx-mode-$expenseId-paymentDate'),
            label: '결제일 환율',
            selected: mode == RateMode.paymentDate,
            onTap: () => onSelect(RateMode.paymentDate),
          ),
          _ModeItem(
            key: Key('fx-mode-$expenseId-settlementDate'),
            label: '정산일 환율',
            selected: mode == RateMode.settlementDate,
            onTap: () => onSelect(RateMode.settlementDate),
          ),
          _ModeItem(
            key: Key('fx-mode-$expenseId-manual'),
            label: '직접 입력',
            selected: mode == RateMode.manual,
            onTap: () => onSelect(RateMode.manual),
          ),
        ],
      ),
    );
  }
}

class _ModeItem extends StatelessWidget {
  const _ModeItem({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Container(
            height: 32,
            decoration: BoxDecoration(
              color: selected ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: selected
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x1F191F28),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(
                fontSize: 11.5,
                color: selected
                    ? AppColors.primaryDeep
                    : AppColors.textTertiary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 적용 환율 상자 — 왼쪽 환율(또는 청구액), 오른쪽 추정 태그와 원화 금액.
class _RateBox extends StatelessWidget {
  const _RateBox({
    required this.expense,
    required this.krwAmount,
    required this.estimated,
    required this.hasCharge,
    required this.rate,
    required this.fallbackDate,
    required this.onTap,
  });

  final Expense expense;
  final int? krwAmount;
  final bool estimated;
  final bool hasCharge;
  final double? rate;
  final DateTime fallbackDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String label = switch (expense.rateMode) {
      RateMode.paymentDate =>
        '적용 환율 · ${formatDotDate(expense.paidAt ?? fallbackDate)}',
      RateMode.settlementDate =>
        '적용 환율 · ${formatDotDate(ExchangeRates.referenceDate)}',
      RateMode.manual => hasCharge ? '적용 금액 · 직접 입력' : '적용 환율 · 직접 입력',
    };
    final String value = rate == null
        ? (hasCharge ? '카드 청구액' : '환율 없음')
        : '1 ${expense.currency} = ${formatRate(rate!)}원';

    return InkWell(
      key: Key('fx-edit-${expense.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFBFC),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    key: Key('fx-rate-${expense.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                if (estimated)
                  _EstimateTag(key: Key('fx-tag-${expense.id}'))
                else if (hasCharge)
                  _ChargeTag(key: Key('fx-tag-${expense.id}')),
                const SizedBox(height: 2),
                Text(
                  krwAmount == null ? '—' : formatWon(krwAmount!),
                  key: Key('fx-amount-${expense.id}'),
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
          ],
        ),
      ),
    );
  }
}

/// `추정` 앰버 태그.
class _EstimateTag extends StatelessWidget {
  const _EstimateTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '추정',
        style: AppTypography.captionSm.copyWith(
          fontSize: 10.5,
          color: AppColors.amberText,
        ),
      ),
    );
  }
}

/// `확정` 태그 — 카드 청구액으로 금액이 확정된 지출.
class _ChargeTag extends StatelessWidget {
  const _ChargeTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '확정',
        style: AppTypography.captionSm.copyWith(
          fontSize: 10.5,
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }
}

// ── ② 참여자별 정산 ─────────────────────────────────────────────────

class _ParticipantsCard extends StatelessWidget {
  const _ParticipantsCard({required this.party, required this.result});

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
            _BalanceRow(party: party, balance: balance),
        ],
      ),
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
          _Avatar(label: member?.initial ?? '?', size: 22, highlighted: false),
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

// ── ③ 누가 누구에게 ─────────────────────────────────────────────────

class _TransferCard extends StatelessWidget {
  const _TransferCard({
    required this.party,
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
              _TransferRow(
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
          _RoundingSegment(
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

class _TransferRow extends StatelessWidget {
  const _TransferRow({
    required this.party,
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
          _Avatar(label: from?.initial ?? '?', size: 32, highlighted: false),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(
              Icons.arrow_forward,
              size: 13,
              color: Color(0xFFB0B8C1),
            ),
          ),
          _Avatar(label: to?.initial ?? '?', size: 32, highlighted: true),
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
class _RoundingSegment extends StatelessWidget {
  const _RoundingSegment({required this.unit, required this.onSelect});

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

// ── ④ 요약 ──────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.party, required this.result});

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

class _SettlementBottomBar extends StatelessWidget {
  const _SettlementBottomBar({required this.onShare});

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

// ── 공통 조각 ────────────────────────────────────────────────────────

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
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.label,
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

// ── 환율 · 청구액 입력 ───────────────────────────────────────────────

/// 직접 입력 결과 — null이면 그 값을 건드리지 않는다.
class _RateEdit {
  const _RateEdit({this.rate, this.charge});

  final double? rate;
  final int? charge;
}

/// 환율·카드 청구액 입력 다이얼로그 — 화면 ④의 `직접 입력`.
///
/// 청구액을 넣으면 그 값이 환산을 덮어쓰고(`추정` 배지가 사라진다), 비워 두고 환율만
/// 넣으면 환율로 계산한다. 둘 다 비우면 저장하지 않는다.
class _RateDialog extends StatefulWidget {
  const _RateDialog({required this.expense, required this.party});

  final Expense expense;
  final Party party;

  static Future<_RateEdit?> show(
    BuildContext context, {
    required Expense expense,
    required Party party,
  }) {
    return showDialog<_RateEdit>(
      context: context,
      builder: (BuildContext context) =>
          _RateDialog(expense: expense, party: party),
    );
  }

  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  late final TextEditingController _rate = TextEditingController(
    text: widget.expense.exchangeRate == null
        ? ''
        : formatRate(widget.expense.exchangeRate!),
  );
  late final TextEditingController _charge = TextEditingController(
    text: widget.expense.krwOverride == null
        ? ''
        : '${widget.expense.krwOverride}',
  );
  String? _error;

  @override
  void dispose() {
    _rate.dispose();
    _charge.dispose();
    super.dispose();
  }

  void _submit() {
    final String rateText = _rate.text.trim().replaceAll(',', '');
    final String chargeText = _charge.text.trim().replaceAll(',', '');
    final double? rate = rateText.isEmpty ? null : double.tryParse(rateText);
    final int? charge = chargeText.isEmpty ? null : int.tryParse(chargeText);

    if (rateText.isNotEmpty && (rate == null || rate <= 0)) {
      setState(() => _error = '환율은 0보다 큰 숫자로 넣어 주세요');
      return;
    }
    if (chargeText.isNotEmpty && (charge == null || charge <= 0)) {
      setState(() => _error = '청구액은 0보다 큰 숫자로 넣어 주세요');
      return;
    }
    if (rateText.isEmpty && chargeText.isEmpty) {
      setState(() => _error = '환율이나 카드 청구액 중 하나는 넣어 주세요');
      return;
    }
    Navigator.of(context).pop(_RateEdit(rate: rate, charge: charge));
  }

  @override
  Widget build(BuildContext context) {
    final String currency = widget.expense.currency;
    return AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text('환율 직접 입력', style: AppTypography.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '1 $currency = ?',
            style: AppTypography.captionSm.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('fx-edit-rate'),
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppTypography.body,
            decoration: const InputDecoration(
              hintText: '환율 (원)',
              suffixText: '원',
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Text(
            '카드 청구액을 넣으면 그 금액이 환율 계산을 대신해요',
            style: AppTypography.captionSm.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('fx-edit-charge'),
            controller: _charge,
            keyboardType: TextInputType.number,
            style: AppTypography.body,
            decoration: const InputDecoration(
              hintText: '카드 청구액',
              suffixText: '원',
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: AppTypography.captionSm.copyWith(color: AppColors.red),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          key: const Key('fx-edit-save'),
          onPressed: _submit,
          child: const Text('저장'),
        ),
      ],
    );
  }
}
