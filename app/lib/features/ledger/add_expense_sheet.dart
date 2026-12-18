import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/scan/scan_quota.dart';
import '../../core/state/scan_quota_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/expense_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/member_chip.dart';
import '../../core/widgets/scan_quota_badge.dart';

/// 지출 추가 시트의 결과 — 저장했거나, 영수증 스캔 검수 화면을 열어 달라는 요청.
sealed class AddExpenseOutcome {
  const AddExpenseOutcome();
}

/// 직접 입력으로 저장한 지출.
final class AddExpenseSaved extends AddExpenseOutcome {
  const AddExpenseSaved(this.expense);

  /// 저장할 지출.
  final Expense expense;
}

/// `영수증 스캔` 탭을 골랐다 — 시트를 닫고 검수 화면으로 넘어간다.
final class AddExpenseScanRequested extends AddExpenseOutcome {
  const AddExpenseScanRequested();
}

/// `메모 붙여넣기` 탭을 골랐다 — 시트를 닫고 메모 일괄 추가 화면으로 넘어간다.
final class AddExpenseMemoRequested extends AddExpenseOutcome {
  const AddExpenseMemoRequested();
}

/// `+ 지출 추가` 바텀시트의 세 갈래 — 직접 입력 / 영수증 스캔 / 메모 붙여넣기.
enum _ExpenseMode { manual, scan, memo }

/// `+ 지출 추가` 바텀시트 — `직접 입력` / `영수증 스캔` / `메모 붙여넣기` 세 탭.
///
/// 직접 입력은 지출명 · 차수 · 통화·금액 · 결제자 · 참여자를 받아 균등 분할 지출을
/// 만든다. 영수증 스캔 탭은 검수 화면(③-b)으로, 메모 붙여넣기 탭은 일괄 추가
/// 화면(③-c)으로 넘긴다 — 품목별 분할·여러 줄 확인은 그 화면이 맡는다.
class AddExpenseSheet extends StatefulWidget {
  const AddExpenseSheet({super.key, required this.party});

  /// 지출을 붙일 모임(통화 기본값·참여자 목록).
  final Party party;

  /// 시트를 열고 결과를 돌려준다(취소하면 null).
  static Future<AddExpenseOutcome?> show(BuildContext context, Party party) {
    return showModalBottomSheet<AddExpenseOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      barrierColor: const Color(0x66191F28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => AddExpenseSheet(party: party),
    );
  }

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _round = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _rate = TextEditingController();

  late String _currency;
  String? _payerId;
  late Set<String> _participants;
  String? _error;

  /// 지금 보고 있는 탭 — 직접 입력 · 영수증 스캔 · 메모 붙여넣기.
  _ExpenseMode _mode = _ExpenseMode.manual;

  /// 저장된 오늘 스캔 사용량을 한 번 읽었는지 — 시트를 열 때마다 최신으로 맞춘다.
  bool _quotaSynced = false;

  static const List<String> _currencies = <String>[
    CurrencyCodes.krw,
    CurrencyCodes.cny,
    CurrencyCodes.jpy,
    CurrencyCodes.twd,
    CurrencyCodes.usd,
  ];

  @override
  void initState() {
    super.initState();
    _currency = widget.party.currency;
    _participants = <String>{...widget.party.memberIds};
    final List<String> rounds = orderedRoundLabels(widget.party.expenses);
    _round.text = '${rounds.length + 1}차';
    final double? rate = widget.party.defaultExchangeRate;
    if (rate != null) {
      _rate.text = formatDecimal(rate);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_quotaSynced) {
      _quotaSynced = true;
      // 날짜가 바뀌었으면 0회로 돌아오게 저장된 값을 다시 읽는다.
      ScanQuotaScope.maybeOf(context)?.refresh();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _round.dispose();
    _amount.dispose();
    _rate.dispose();
    super.dispose();
  }

  bool get _isForeign => _currency != CurrencyCodes.krw;

  double? get _amountValue =>
      double.tryParse(_amount.text.trim().replaceAll(',', ''));

  double? get _rateValue => double.tryParse(_rate.text.trim());

  void _submit() {
    final String title = _title.text.trim();
    final double? amount = _amountValue;
    if (title.isEmpty) {
      setState(() => _error = '지출명을 적어 주세요');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = '금액을 적어 주세요');
      return;
    }
    if (_participants.isEmpty) {
      setState(() => _error = '참여자를 한 명 이상 골라 주세요');
      return;
    }
    if (_isForeign && (_rateValue == null || _rateValue! <= 0)) {
      setState(() => _error = '환율을 적어 주세요');
      return;
    }

    final String roundLabel = _round.text.trim();
    final Expense expense = Expense(
      id: 'e-${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      originalAmount: amount,
      currency: _currency,
      rateMode: widget.party.defaultRateMode,
      exchangeRate: _isForeign ? _rateValue : null,
      roundLabel: roundLabel.isEmpty ? null : roundLabel,
      paidByMemberId: _payerId,
      isFromPool: _payerId == null,
      participantIds: <String>[
        for (final Member member in widget.party.members)
          if (_participants.contains(member.id)) member.id,
      ],
      paidAt: DateTime.now(),
    );
    Navigator.of(context).pop(AddExpenseSaved(expense));
  }

  /// `영수증 스캔`으로 넘긴다 — 시트를 닫고 호출한 화면이 검수 화면을 연다.
  void _requestScan() {
    Navigator.of(context).pop(const AddExpenseScanRequested());
  }

  /// `메모 붙여넣기`로 넘긴다 — 시트를 닫고 호출한 화면이 일괄 추가 화면을 연다.
  void _requestMemo() {
    Navigator.of(context).pop(const AddExpenseMemoRequested());
  }

  @override
  Widget build(BuildContext context) {
    final List<String> rounds = orderedRoundLabels(widget.party.expenses);
    final ScanQuota quota =
        ScanQuotaScope.maybeOf(context)?.quota ?? const ScanQuota();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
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
              Text('지출 추가', style: AppTypography.title),
              const SizedBox(height: 16),
              _ExpenseModeTabs(
                mode: _mode,
                onChanged: (_ExpenseMode mode) => setState(() => _mode = mode),
              ),
              const SizedBox(height: 16),
              if (_mode == _ExpenseMode.scan)
                _ScanEntryCard(
                  quota: quota,
                  onTap: quota.isExhausted ? null : _requestScan,
                )
              else if (_mode == _ExpenseMode.memo)
                _MemoEntryCard(onTap: _requestMemo)
              else ...<Widget>[
                const _FieldLabel('지출명'),
                TextField(
                  key: const Key('add-expense-title'),
                  controller: _title,
                  autofocus: true,
                  style: AppTypography.titleSm,
                  decoration: const InputDecoration(hintText: '예: 저녁 식사'),
                  onChanged: (_) => setState(() => _error = null),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('차수'),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('add-expense-round'),
                        controller: _round,
                        style: AppTypography.body,
                        decoration: const InputDecoration(
                          hintText: '1차',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final String round in rounds.reversed.take(3))
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: _Pill(
                          label: round,
                          selected: _round.text.trim() == round,
                          onTap: () => setState(() => _round.text = round),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const _FieldLabel('통화'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final String currency in _currencies)
                      _Pill(
                        label: _currencyLabel(currency),
                        selected: _currency == currency,
                        onTap: () => setState(() {
                          _currency = currency;
                          _error = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const _FieldLabel('금액'),
                          TextField(
                            key: const Key('add-expense-amount'),
                            controller: _amount,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]'),
                              ),
                            ],
                            style: AppTypography.titleSm,
                            onChanged: (_) => setState(() => _error = null),
                            decoration: InputDecoration(
                              hintText: _isForeign ? '예: 100' : '예: 25,000',
                              suffixText: _isForeign ? _currency : '원',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isForeign) ...<Widget>[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _FieldLabel('1 $_currency ='),
                            TextField(
                              key: const Key('add-expense-rate'),
                              controller: _rate,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: <TextInputFormatter>[
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.]'),
                                ),
                              ],
                              style: AppTypography.titleSm,
                              onChanged: (_) => setState(() => _error = null),
                              decoration: const InputDecoration(
                                hintText: '예: 195',
                                suffixText: '원',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                const _FieldLabel('결제자'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _Pill(
                      label: '공금',
                      selected: _payerId == null,
                      onTap: () => setState(() => _payerId = null),
                    ),
                    for (final Member member in widget.party.members)
                      MemberChip(
                        key: Key('add-expense-payer-${member.id}'),
                        name: member.name,
                        isLeader: member.isLeader,
                        selected: _payerId == member.id,
                        showExcludedLabel: false,
                        onTap: () => setState(() => _payerId = member.id),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _FieldLabel('참여자 ${_participants.length}명'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final Member member in widget.party.members)
                      MemberChip(
                        key: Key('add-expense-participant-${member.id}'),
                        name: member.name,
                        isLeader: member.isLeader,
                        selected: _participants.contains(member.id),
                        onTap: () => setState(() {
                          if (_participants.contains(member.id)) {
                            _participants.remove(member.id);
                          } else {
                            _participants.add(member.id);
                          }
                          _error = null;
                        }),
                      ),
                  ],
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: AppTypography.caption.copyWith(color: AppColors.red),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    key: const Key('add-expense-save'),
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: AppTypography.button,
                    ),
                    child: const Text('지출 저장'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _currencyLabel(String currency) {
  return switch (currency) {
    CurrencyCodes.krw => '원',
    CurrencyCodes.cny => 'CNY',
    CurrencyCodes.jpy => 'JPY',
    CurrencyCodes.twd => 'TWD',
    CurrencyCodes.usd => 'USD',
    _ => currency,
  };
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: AppTypography.captionSm.copyWith(color: AppColors.textTertiary),
      ),
    );
  }
}

/// 통화·차수 선택용 작은 알약.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primarySoft : AppColors.chipBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: AppTypography.label.copyWith(
              color: selected ? AppColors.primaryDeep : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// `직접 입력 / 영수증 스캔 / 메모 붙여넣기` 탭 — 시트 안에서 세 갈래를 고른다.
class _ExpenseModeTabs extends StatelessWidget {
  const _ExpenseModeTabs({required this.mode, required this.onChanged});

  /// 지금 고른 갈래.
  final _ExpenseMode mode;

  /// 탭 변경.
  final ValueChanged<_ExpenseMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.chipBg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _TabButton(
              key: const Key('add-expense-tab-manual'),
              label: '직접 입력',
              selected: mode == _ExpenseMode.manual,
              onTap: () => onChanged(_ExpenseMode.manual),
            ),
          ),
          Expanded(
            child: _TabButton(
              key: const Key('add-expense-tab-scan'),
              label: '영수증 스캔',
              selected: mode == _ExpenseMode.scan,
              onTap: () => onChanged(_ExpenseMode.scan),
            ),
          ),
          Expanded(
            child: _TabButton(
              key: const Key('add-expense-tab-memo'),
              label: '메모 붙여넣기',
              selected: mode == _ExpenseMode.memo,
              onTap: () => onChanged(_ExpenseMode.memo),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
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
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1A191F28),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppTypography.label.copyWith(
            color: selected ? AppColors.primaryDeep : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// 영수증 스캔 탭 — 검수 화면으로 가는 카드.
///
/// 카드 아래쪽에 오늘 남은 스캔 횟수 배지(`오늘 9/10회 남음`)를 두고, 한도를 다 썼으면
/// 버튼을 잠근다(다음 날 0시에 다시 채워진다).
class _ScanEntryCard extends StatelessWidget {
  const _ScanEntryCard({required this.quota, required this.onTap});

  /// 오늘 남은 스캔 횟수.
  final ScanQuota quota;

  /// 스캔 화면 열기 — 한도를 다 썼으면 null(버튼 잠금).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool exhausted = quota.isExhausted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('영수증 사진으로 품목까지', style: AppTypography.titleSm),
              const SizedBox(height: 4),
              Text(
                '가게·품목·금액을 읽어 품목별로 나눌 준비를 해 둬요. '
                '사진의 위치 정보(EXIF)는 보내기 전에 지워요.',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '저장 전에 검수 화면에서 금액과 품목을 확인해요.',
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.amberText,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  ScanQuotaBadge(
                    key: const Key('add-expense-scan-quota'),
                    quota: quota,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      exhausted
                          ? '0시에 다시 채워져요'
                          : '1일 ${quota.limit}회 · 사진 1장당 1회',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            key: const Key('add-expense-scan'),
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: exhausted ? AppColors.chipBg : AppColors.primary,
              foregroundColor: exhausted
                  ? AppColors.textTertiary
                  : Colors.white,
              disabledBackgroundColor: AppColors.chipBg,
              disabledForegroundColor: AppColors.textTertiary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: AppTypography.button,
            ),
            child: Text(exhausted ? '오늘 스캔을 다 썼어요' : '영수증 스캔'),
          ),
        ),
      ],
    );
  }
}

/// 메모 붙여넣기 탭 — 여러 줄을 한 번에 넣는 화면으로 가는 카드.
class _MemoEntryCard extends StatelessWidget {
  const _MemoEntryCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('여러 줄을 한 번에', style: AppTypography.titleSm),
              const SizedBox(height: 4),
              Text(
                '메모나 카드 승인 문자를 붙여넣으면 한 줄을 지출 1건으로 읽어요. '
                '금액·통화·차수는 저장 전에 고칠 수 있어요.',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '붙여넣기  →  줄마다 확인  →  한 번에 저장',
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            key: const Key('add-expense-memo'),
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: AppTypography.button,
            ),
            child: const Text('메모 붙여넣기'),
          ),
        ),
      ],
    );
  }
}
