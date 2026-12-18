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
import '../memo_import/memo_import_screen.dart';
import '../scan_review/receipt_scan_flow.dart';
import '../settlement/settlement_screen.dart';
import 'add_expense_sheet.dart';
import 'expense_card.dart';
import 'ledger_bars.dart';
import 'ledger_member_dialog.dart';
import 'ledger_round_section.dart';
import 'ledger_summary_card.dart';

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
        appBar: LedgerTopBar(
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
      appBar: LedgerTopBar(
        title: party.title,
        onBack: () => Navigator.of(context).maybePop(),
        onMenu: () => _showMenu(party),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: <Widget>[
            LedgerSummaryCard(party: party, result: result),
            const SizedBox(height: 10),
            LedgerParticipantsCard(
              party: party,
              onAddMember: () => _addMember(party),
              onChangeLeader: (Member member) => _confirmLeader(party, member),
            ),
            if (rounds.length > 1) ...<Widget>[
              const SizedBox(height: 12),
              LedgerRoundTabs(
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
              LedgerEmptyExpenses(onAdd: () => _addExpense(party))
            else
              for (final Expense expense in visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: RepaintBoundary(
                    child: ExpenseCard(
                      party: party,
                      expense: expense,
                      krwAmount: result.krwOfExpense(expense.id) ?? 0,
                      onToggleMember: (String memberId) =>
                          unawaited(_toggleMember(party, expense, memberId)),
                    ),
                  ),
                ),
            if (party.expenses.isNotEmpty) const LedgerRoundNote(),
          ],
        ),
      ),
      bottomNavigationBar: LedgerBottomBar(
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
    final String? name = await AddMemberDialog.show(context);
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
