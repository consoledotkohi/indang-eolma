import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/engine/settlement_engine.dart';
import '../../core/models/models.dart';
import '../../core/state/party_controller.dart';
import '../../core/state/party_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/exchange_rates.dart';
import '../../core/utils/expense_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/member_chip.dart';
import '../memo_import/memo_import_screen.dart';
import '../scan_review/receipt_scan_flow.dart';
import '../settlement/settlement_screen.dart';
import 'add_expense_sheet.dart';
import 'expense_card.dart';

/// ② 모임 상세 / 지출·차수별 인원 관리 — 시안 `indang-design-2-ledger.png`.
///
/// 위쪽 요약(걷은 공금 · 총 지출 · 내 정산)은 언제나 [SettlementEngine]의 최신 결과이고,
/// 지출 카드의 참여자 칩을 누르면 그 차수의 인원이 바뀌어 합계·순액이 즉시 다시 계산된다.
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key, required this.partyId});

  /// 볼 모임 id.
  final String partyId;

  /// 모임 상세 라우트.
  static Route<void> route(String partyId) {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) => LedgerScreen(partyId: partyId),
    );
  }

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  /// 선택한 차수 필터(``null``이면 전체).
  String? _roundFilter;

  @override
  Widget build(BuildContext context) {
    final PartyController controller = PartyScope.of(context);
    final Party? party = controller.partyById(widget.partyId);
    if (party == null) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        appBar: _LedgerTopBar(
          title: '모임',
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

    // 홈·정산 결과와 같은 환율표를 넘겨 세 화면의 금액이 어긋나지 않게 한다.
    final Map<String, double> rates = ExchangeRates.forParty(party);
    final SettlementResult result = SettlementEngine.calculate(
      party: party,
      paymentRates: rates,
      settlementRates: rates,
    );
    final List<String> rounds = orderedRoundLabels(party.expenses);
    final String? activeFilter =
        _roundFilter != null && rounds.contains(_roundFilter)
        ? _roundFilter
        : null;
    final List<Expense> visible = activeFilter == null
        ? party.expenses
        : <Expense>[
            for (final Expense expense in party.expenses)
              if ((expense.roundLabel ?? '').trim() == activeFilter) expense,
          ];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _LedgerTopBar(
        title: party.title,
        onBack: () => Navigator.of(context).maybePop(),
        onMenu: () => _showMenu(party),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: <Widget>[
            _SummaryCard(party: party, result: result),
            const SizedBox(height: 10),
            _ParticipantsCard(
              party: party,
              onAddMember: () => _addMember(party),
              onChangeLeader: (Member member) => _confirmLeader(party, member),
            ),
            if (rounds.length > 1) ...<Widget>[
              const SizedBox(height: 12),
              _RoundTabs(
                rounds: rounds,
                totalCount: party.expenses.length,
                counts: <String, int>{
                  for (final String round in rounds)
                    round: party.expenses
                        .where(
                          (Expense expense) =>
                              (expense.roundLabel ?? '').trim() == round,
                        )
                        .length,
                },
                selected: activeFilter,
                onSelect: (String? round) =>
                    setState(() => _roundFilter = round),
              ),
            ],
            const SizedBox(height: 9),
            if (visible.isEmpty)
              _EmptyExpenses(onAdd: () => _addExpense(party))
            else
              for (final Expense expense in visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: ExpenseCard(
                    party: party,
                    expense: expense,
                    krwAmount: result.krwOfExpense(expense.id) ?? 0,
                    onToggleMember: (String memberId) =>
                        unawaited(_toggleMember(party, expense, memberId)),
                  ),
                ),
            if (party.expenses.isNotEmpty) const _RoundNote(),
          ],
        ),
      ),
      bottomNavigationBar: _LedgerBottomBar(
        onAddExpense: () => _addExpense(party),
        onSettle: () =>
            Navigator.of(context).push(SettlementScreen.route(party.id)),
      ),
    );
  }

  /// 참여자 칩 토글 — 뺀 사람은 그 지출의 부담에서 빠지고, 다시 켜면 들어온다.
  ///
  /// 품목별 지출은 품목 참여자 목록도 함께 좁힌다(목록이 비면 지출 참여자를 상속).
  Future<void> _toggleMember(
    Party party,
    Expense expense,
    String memberId,
  ) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final List<String> current = effectiveParticipantIds(party, expense);
    final bool included = current.contains(memberId);

    if (included && current.length <= 1) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('참여자를 모두 뺄 수는 없어요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final List<String> next = included
        ? <String>[
            for (final String id in current)
              if (id != memberId) id,
          ]
        : <String>[
            for (final Member member in party.members)
              if (current.contains(member.id) || member.id == memberId)
                member.id,
          ];

    final Expense updated = expense.copyWith(
      participantIds: next,
      items: <ExpenseItem>[
        for (final ExpenseItem item in expense.items)
          if (item.participantIds.isEmpty)
            item
          else
            item.copyWith(
              participantIds: <String>[
                for (final String id in item.participantIds)
                  if (next.contains(id)) id,
              ],
            ),
      ],
    );
    await controller.replaceExpense(party: party, expense: updated);
  }

  /// `+ 지출 추가` — 직접 입력이면 바로 저장하고, 영수증 스캔·메모 붙여넣기는
  /// 해당 화면을 연다.
  Future<void> _addExpense(Party party) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final AddExpenseOutcome? outcome = await AddExpenseSheet.show(
      context,
      party,
    );
    if (outcome == null) {
      return;
    }
    switch (outcome) {
      case AddExpenseSaved(expense: final Expense expense):
        await controller.addExpense(party: party, expense: expense);
      case AddExpenseScanRequested():
        if (!mounted) {
          return;
        }
        final Expense? scanned = await startReceiptScan(context, party);
        if (scanned == null) {
          return;
        }
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('${scanned.title} 지출을 추가했어요'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      case AddExpenseMemoRequested():
        if (!mounted) {
          return;
        }
        final int? added = await Navigator.of(context)
            .push(MemoImportScreen.route(party.id));
        if (added == null || !mounted) {
          return;
        }
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('$added건 지출을 추가했어요'),
              behavior: SnackBarBehavior.floating,
            ),
          );
    }
  }

  Future<void> _addMember(Party party) async {
    final PartyController controller = PartyScope.of(context);
    final String? name = await _AddMemberDialog.show(context);
    if (name == null || name.trim().isEmpty) {
      return;
    }
    await controller.addMember(party: party, name: name);
  }

  Future<void> _confirmLeader(Party party, Member member) async {
    if (member.isLeader) {
      return;
    }
    final PartyController controller = PartyScope.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('${member.name}님을 총무로 바꿀까요?', style: AppTypography.title),
        content: Text(
          '남은 공금을 들고 정산을 마무리하는 사람이 바뀝니다.',
          style: AppTypography.body.copyWith(color: AppColors.textSecondary),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('ledger-change-leader-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('바꾸기'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await controller.setLeader(party: party, memberId: member.id);
  }

  Future<void> _showMenu(Party party) async {
    final PartyController controller = PartyScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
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
                Text(party.title, style: AppTypography.title),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final bool? confirmed = await showDialog<bool>(
                      context: sheetContext,
                      builder: (BuildContext dialogContext) => AlertDialog(
                        backgroundColor: AppColors.card,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        title: Text('모임을 지울까요?', style: AppTypography.title),
                        content: Text(
                          '지출과 참여자 기록이 함께 지워지고 되돌릴 수 없어요.',
                          style: AppTypography.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: const Text('취소'),
                          ),
                          TextButton(
                            key: const Key('ledger-delete-confirm'),
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            child: const Text('지우기'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true) {
                      return;
                    }
                    // 시트와 상세 화면을 먼저 닫고 지운다 — 지운 직후 "모임을 찾을 수
                    // 없습니다"가 한 프레임 스쳐 지나가지 않게.
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    if (mounted) {
                      Navigator.of(context).maybePop();
                    }
                    await controller.deleteParty(party.id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Text(
                          '모임 삭제',
                          style: AppTypography.bodyStrong.copyWith(
                            color: AppColors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 참여자 이름 입력 다이얼로그 — 자기 컨트롤러를 스스로 정리한다.
class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  static Future<String?> show(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) => const _AddMemberDialog(),
    );
  }

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text('참여자 추가', style: AppTypography.title),
      content: TextField(
        key: const Key('ledger-add-member-name'),
        controller: _name,
        autofocus: true,
        style: AppTypography.body,
        decoration: const InputDecoration(hintText: '이름'),
        onSubmitted: (String value) => Navigator.of(context).pop(value),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          key: const Key('ledger-add-member-confirm'),
          onPressed: () => Navigator.of(context).pop(_name.text),
          child: const Text('추가'),
        ),
      ],
    );
  }
}

// ── 상단 바 ──────────────────────────────────────────────────────────

class _LedgerTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _LedgerTopBar({required this.title, required this.onBack, this.onMenu});

  final String title;
  final VoidCallback onBack;
  final VoidCallback? onMenu;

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
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSm,
              ),
            ),
            if (onMenu != null)
              IconButton(
                onPressed: onMenu,
                tooltip: '모임 메뉴',
                icon: const Icon(
                  Icons.more_horiz,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── 요약 카드 ────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.party, required this.result});

  final Party party;
  final SettlementResult result;

  @override
  Widget build(BuildContext context) {
    final Member? leader = party.members.isEmpty
        ? null
        : (party.leader ?? party.members.first);
    final List<Expense> advanceExpenses = <Expense>[
      for (final Expense expense in party.expenses)
        if (!expense.isFromPool && expense.paidByMemberId == leader?.id)
          expense,
    ];
    final int advance = advanceExpenses.fold<int>(
      0,
      (int sum, Expense expense) =>
          sum + (result.krwOfExpense(expense.id) ?? 0),
    );
    final MemberBalance? myBalance = leader == null
        ? null
        : result.balanceOf(leader.id);
    final int myNet = myBalance?.netKrw ?? 0;
    // 공금이 모자라면 그 사실이 더 급하고, 아니면 총무 개인 선결제를 알린다.
    final String? warnText = result.remainingPoolKrw < 0
        ? '공금이 ${formatWon(-result.remainingPoolKrw)} 모자라 총무가 대납했어요'
        : (advance > 0
              ? '총무가 ${formatWon(advance)} 먼저 냈어요 · '
                    '${advanceExpenses.last.title}'
              : null);
    final String myDirection = myNet > 0
        ? '받을 돈'
        : (myNet < 0 ? '보낼 돈' : '정산 완료');
    final Color myColor = myNet > 0
        ? AppColors.primary
        : (myNet < 0 ? AppColors.red : AppColors.greenDeep);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryColumn(
                  label: '걷은 공금',
                  value: formatWon(result.pooledFundKrw),
                ),
              ),
              Container(
                width: 1,
                height: 36,
                color: AppColors.divider,
                margin: const EdgeInsets.only(right: 15),
              ),
              Expanded(
                child: _SummaryColumn(
                  label: '총 지출',
                  value: formatWon(result.totalSpentKrw),
                  valueKey: const Key('ledger-summary-total'),
                ),
              ),
            ],
          ),
          if (warnText != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _AmberBanner(warnText),
            ),
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '내 정산',
                  style: AppTypography.captionSm.copyWith(
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (leader != null) ...<Widget>[
                  const SizedBox(width: 4),
                  Text(
                    '· ${leader.name}',
                    style: AppTypography.captionSm.copyWith(
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  myDirection,
                  key: const Key('ledger-my-net-direction'),
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: myColor,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  formatWon(myNet.abs()),
                  key: const Key('ledger-my-net'),
                  style: AppTypography.numeric(
                    AppTypography.titleSm.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: myColor,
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

class _SummaryColumn extends StatelessWidget {
  const _SummaryColumn({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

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
          key: valueKey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.numeric(
            AppTypography.money.copyWith(fontSize: 19, letterSpacing: -0.76),
          ),
        ),
      ],
    );
  }
}

class _AmberBanner extends StatelessWidget {
  const _AmberBanner(this.text);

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
            size: 14,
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

// ── 참여자 · 차수 탭 ─────────────────────────────────────────────────

class _ParticipantsCard extends StatelessWidget {
  const _ParticipantsCard({
    required this.party,
    required this.onAddMember,
    required this.onChangeLeader,
  });

  final Party party;
  final VoidCallback onAddMember;
  final ValueChanged<Member> onChangeLeader;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '참여자 ${party.memberCount}명 · 칩을 길게 누르면 총무가 바뀌어요',
            style: AppTypography.captionSm.copyWith(
              fontSize: 11.5,
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final Member member in party.members)
                MemberChip(
                  key: Key('ledger-member-${member.id}'),
                  name: member.name,
                  isLeader: member.isLeader,
                  onLongPress: () => onChangeLeader(member),
                ),
              AddMemberChip(onTap: onAddMember),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundTabs extends StatelessWidget {
  const _RoundTabs({
    required this.rounds,
    required this.totalCount,
    required this.counts,
    required this.selected,
    required this.onSelect,
  });

  final List<String> rounds;
  final int totalCount;
  final Map<String, int> counts;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF1F4),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: <Widget>[
          _RoundTab(
            key: const Key('round-tab-all'),
            label: '전체',
            count: totalCount,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final String round in rounds)
            _RoundTab(
              key: Key('round-tab-$round'),
              label: round,
              count: counts[round] ?? 0,
              selected: selected == round,
              onTap: () => onSelect(round),
            ),
        ],
      ),
    );
  }
}

class _RoundTab extends StatelessWidget {
  const _RoundTab({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 34,
            decoration: BoxDecoration(
              color: selected ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: selected
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x1A191F28),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      color: selected
                          ? AppColors.textPrimary
                          : AppColors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '$count',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    color: selected
                        ? AppColors.primary
                        : const Color(0xFFB0B8C1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyExpenses extends StatelessWidget {
  const _EmptyExpenses({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('아직 지출이 없어요', style: AppTypography.titleSm),
          const SizedBox(height: 4),
          Text(
            '아래 + 지출 추가로 첫 지출을 넣어 보세요',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onAdd,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              foregroundColor: AppColors.primary,
            ),
            child: Text(
              '지출 추가',
              style: AppTypography.label.copyWith(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundNote extends StatelessWidget {
  const _RoundNote();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 11, 4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline, size: 13, color: Color(0xFFB0B8C1)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '차수는 서로 독립이에요. 2차에서 뺀 사람도 3차에서 다시 켜면 포함됩니다.',
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 하단 버튼 ────────────────────────────────────────────────────────

class _LedgerBottomBar extends StatelessWidget {
  const _LedgerBottomBar({required this.onAddExpense, required this.onSettle});

  final VoidCallback onAddExpense;
  final VoidCallback onSettle;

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
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 104,
              height: 54,
              child: OutlinedButton(
                key: const Key('ledger-add-expense'),
                onPressed: onAddExpense,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  backgroundColor: AppColors.card,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 14.5),
                  padding: EdgeInsets.zero,
                ),
                child: const Text('+ 지출 추가'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  key: const Key('ledger-settle'),
                  onPressed: onSettle,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: const Text('정산 결과 보기'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
