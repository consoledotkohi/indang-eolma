import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/platform/app_clipboard.dart';
import '../../core/scan/text_memo_parser.dart';
import '../../core/state/party_controller.dart';
import '../../core/state/party_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/toss/toss_bridge_scope.dart';
import '../../core/utils/expense_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/draft_restore_banner.dart';
import '../../core/widgets/member_chip.dart';
import '../../platform/app_platform_scope.dart';

/// ③-c 메모·문자 일괄 추가 — 붙여넣은 여러 줄을 지출로 한 번에 넣는다.
///
/// 위에서부터 메모 입력(클립보드 붙여넣기·예시 채우기) · 결제자 · 줄마다 미리보기
/// 카드(이름·금액·통화·차수·참여자 인라인 수정/삭제) · 읽지 못한 줄 앰버 안내 순이고,
/// 아래 `N건 지출 한 번에 추가`가 [PartyController.addExpenses]로 **저장 1회**에 넣는다.
/// 저장을 마치면 화면을 닫고 추가한 건수를 돌려준다(취소하면 null).
///
/// 쓰던 내용은 250ms 쉬는 순간과 화면을 닫는 순간에 그 모임의 메모 초안으로 저장되고,
/// 다시 열면 고친 그대로 되살아난다(`DraftRepository`). 저장을 마치면 초안은 지운다.
class MemoImportScreen extends StatefulWidget {
  const MemoImportScreen({super.key, required this.partyId});

  /// 지출을 붙일 모임 id.
  final String partyId;

  /// 라우트 — 저장한 건수를 결과로 돌려준다(뒤로 닫으면 null).
  static Route<int> route(String partyId) {
    return MaterialPageRoute<int>(
      builder: (BuildContext context) => MemoImportScreen(partyId: partyId),
    );
  }

  @override
  State<MemoImportScreen> createState() => _MemoImportScreenState();
}

/// 미리보기 한 줄 — 화면에서 고친 값이 여기에 남는다.
class _MemoDraft {
  _MemoDraft({
    required this.lineNumber,
    required this.raw,
    required this.title,
    required this.amount,
    required this.currency,
    required this.roundLabel,
    required this.participantIds,
  });

  factory _MemoDraft.fromLine(MemoLine line, Party party, String? round) {
    return _MemoDraft(
      lineNumber: line.lineNumber,
      raw: line.raw,
      title: line.title,
      amount: line.amount,
      currency: line.currency,
      // 줄에 `1차` 같은 차수가 없으면 모임의 다음 차수로 넣는다 — 차수 탭에서
      // 빠져 보이지 않게 하고, 필요하면 카드의 차수 알약으로 바꾸거나 지운다.
      roundLabel: line.roundLabel ?? round,
      participantIds: <String>{...party.memberIds},
    );
  }

  /// 원문 줄 번호 — 미리보기 카드의 식별자.
  final int lineNumber;

  /// 붙여넣은 원문(카드 아래 안내에 쓴다).
  final String raw;

  String title;
  double amount;
  String currency;
  String? roundLabel;
  final Set<String> participantIds;
}

class _MemoImportScreenState extends State<MemoImportScreen> {
  final TextEditingController _input = TextEditingController();
  final Map<int, TextEditingController> _titleControllers =
      <int, TextEditingController>{};
  final Map<int, TextEditingController> _amountControllers =
      <int, TextEditingController>{};

  List<_MemoDraft> _drafts = <_MemoDraft>[];
  List<MemoUnparsedLine> _unparsed = <MemoUnparsedLine>[];
  String? _payerId;
  String? _error;

  /// 초안 저장소를 잡을 때 쓴다 — `dispose`에서는 `context`를 다시 볼 수 없다.
  PartyController? _controller;

  /// 디바운스 타이머 — 마지막 수정에서 250ms 쉬면 저장한다.
  Timer? _saveTimer;

  /// 저장된 초안을 되살렸는지(상단 배너·초안 비우기).
  bool _restoredDraft = false;

  /// 초안 복구는 한 번만 — 첫 의존성 계산 때 저장소를 읽는다.
  bool _restoreHandled = false;

  /// 저장을 마치고 닫는 중인지 — 이탈 저장이 방금 지운 초안을 되살리지 않게 한다.
  bool _completed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = PartyScope.maybeOf(context);
    if (_restoreHandled) {
      return;
    }
    final Party? party = _party;
    if (party == null) {
      return;
    }
    _restoreHandled = true;
    final MemoDraft? stored = _controller?.memoDraft(widget.partyId);
    if (stored != null) {
      _restoreDraft(stored, party);
    }
  }

  @override
  void dispose() {
    // 화면을 닫는 순간의 값을 그대로 남긴다(뒤로 가기·앱 전환 모두 여기로 온다).
    _persistNow();
    _saveTimer?.cancel();
    _input.dispose();
    for (final TextEditingController controller in _titleControllers.values) {
      controller.dispose();
    }
    for (final TextEditingController controller in _amountControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Party? get _party => PartyScope.maybeOf(context)?.partyById(widget.partyId);

  /// 저장된 초안을 화면에 그대로 되살린다 — 원문·결제자·줄별 수정분(지운 줄 포함).
  void _restoreDraft(MemoDraft stored, Party party) {
    _input.text = stored.sourceText;
    _payerId = stored.payerId;
    final Set<String> memberIds = party.memberIds.toSet();
    final List<_MemoDraft> rows = <_MemoDraft>[];
    for (final MemoDraftLine line in stored.lines) {
      rows.add(
        _MemoDraft(
          lineNumber: line.lineNumber,
          raw: line.raw,
          title: line.title,
          amount: line.amount,
          currency: line.currency,
          roundLabel: line.roundLabel,
          participantIds: <String>{
            for (final String id in line.participantIds)
              if (memberIds.contains(id)) id,
          },
        ),
      );
      _titleControllers[line.lineNumber] = TextEditingController(
        text: line.title,
      );
      _amountControllers[line.lineNumber] = TextEditingController(
        text: formatDecimal(line.amount),
      );
    }
    // 원문에서 지운 줄이 다시 살아나지 않도록, '읽지 못한 줄'만 다시 계산한다.
    _unparsed = TextMemoParser.parse(
      stored.sourceText,
      defaultCurrency: party.currency,
    ).unparsedLines;
    _drafts = rows;
    _restoredDraft = true;
  }

  /// 지금 화면 값을 초안 모양으로 만든다.
  MemoDraft _collectDraft() {
    return MemoDraft(
      sourceText: _input.text,
      payerId: _payerId,
      lines: <MemoDraftLine>[
        for (final _MemoDraft draft in _drafts)
          MemoDraftLine(
            lineNumber: draft.lineNumber,
            raw: draft.raw,
            title: _titleControllers[draft.lineNumber]?.text ?? draft.title,
            amount: _amountOf(draft),
            currency: draft.currency,
            roundLabel: draft.roundLabel,
            participantIds: draft.participantIds.toList(),
          ),
      ],
    );
  }

  /// 그 줄의 지금 금액 — 입력창 글자를 먼저 본다(사용자가 고친 그대로).
  double _amountOf(_MemoDraft draft) {
    final String text =
        _amountControllers[draft.lineNumber]?.text.trim().replaceAll(',', '') ??
        '';
    return double.tryParse(text) ?? draft.amount;
  }

  /// 수정이 끝나면 잠기 저장한다 — 타자마다 파일을 쓰지 않게 250ms 디바운스.
  void _scheduleSave() {
    _saveTimer?.cancel();
    if (_completed) {
      return;
    }
    _saveTimer = Timer(const Duration(milliseconds: 250), _persistNow);
  }

  /// 지금 값을 초안으로 저장한다. 빈 초안이면 저장하지 않고 지운다.
  void _persistNow() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final PartyController? controller = _controller;
    if (_completed || controller == null) {
      return;
    }
    final MemoDraft draft = _collectDraft();
    if (draft.isEmpty) {
      // 입력을 지우고 나갔으면 예전 초안을 다시 보여 주지 않는다.
      unawaited(controller.clearMemoDraft(widget.partyId));
      _restoredDraft = false;
      return;
    }
    unawaited(controller.saveMemoDraft(widget.partyId, draft));
  }

  /// `초안 비우기` — 저장된 초안과 화면 값을 모두 비우고 처음부터 시작한다.
  void _clearDraft() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final PartyController? controller = _controller;
    if (controller != null) {
      unawaited(controller.clearMemoDraft(widget.partyId));
    }
    setState(() {
      _input.clear();
      _drafts = <_MemoDraft>[];
      _unparsed = <MemoUnparsedLine>[];
      _payerId = null;
      _error = null;
      _restoredDraft = false;
    });
  }

  /// 메모를 다시 읽어 미리보기를 새로 만든다 — 입력이 바뀔 때만 부른다.
  void _reparse() {
    final Party? party = _party;
    if (party == null) {
      return;
    }
    final MemoParseResult result = TextMemoParser.parse(
      _input.text,
      defaultCurrency: party.currency,
    );
    final List<_MemoDraft> drafts = <_MemoDraft>[];
    final String? nextRound = _nextRoundLabel(party);
    for (final MemoLine line in result.lines) {
      final _MemoDraft draft = _MemoDraft.fromLine(line, party, nextRound);
      drafts.add(draft);
      _titleControllers
              .putIfAbsent(
                line.lineNumber,
                () => TextEditingController(text: draft.title),
              )
              .text =
          draft.title;
      _amountControllers
          .putIfAbsent(
            line.lineNumber,
            () => TextEditingController(text: formatDecimal(draft.amount)),
          )
          .text = formatDecimal(
        draft.amount,
      );
    }
    setState(() {
      _drafts = drafts;
      _unparsed = result.unparsedLines;
      _error = null;
    });
    _scheduleSave();
  }

  Future<void> _pasteFromClipboard() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    // 토스 미니앱 빌드에서는 토스 SDK 클립보드 권한 흐름을 먼저 타고, 못 쓰면 기본
    // 클립보드로 넘어간다.
    final String text = (await readTextFromClipboard(
      platform: AppPlatformScope.of(context),
      bridge: TossBridgeScope.maybeOf(context),
    )).trim();
    if (!mounted) {
      return;
    }
    if (text.isEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('클립보드에 붙여넣을 글자가 없어요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    _input.text = text;
    _reparse();
  }

  void _fillExample() {
    _input.text = TextMemoParser.exampleText;
    _reparse();
  }

  /// 화면의 값을 [Expense]로 옮긴다. 값이 잘못된 줄이 있으면 null을 돌려준다.
  List<Expense>? _buildExpenses(Party party) {
    final List<Expense> expenses = <Expense>[];
    for (int i = 0; i < _drafts.length; i++) {
      final _MemoDraft draft = _drafts[i];
      final String title = draft.title.trim();
      final double amount = _amountOf(draft);
      if (title.isEmpty) {
        setState(() => _error = '${i + 1}번째 지출 이름을 적어 주세요');
        return null;
      }
      if (amount <= 0) {
        setState(() => _error = '${i + 1}번째 지출 금액을 다시 확인해 주세요');
        return null;
      }
      if (draft.participantIds.isEmpty) {
        setState(() => _error = '${i + 1}번째 지출의 참여자를 골라 주세요');
        return null;
      }
      expenses.add(
        Expense(
          id: 'e-${DateTime.now().microsecondsSinceEpoch}-$i',
          title: title,
          originalAmount: amount,
          currency: draft.currency,
          rateMode: party.defaultRateMode,
          exchangeRate: _rateFor(party, draft.currency),
          roundLabel: draft.roundLabel,
          paidByMemberId: _payerId,
          isFromPool: _payerId == null,
          participantIds: <String>[
            for (final Member member in party.members)
              if (draft.participantIds.contains(member.id)) member.id,
          ],
          paidAt: DateTime.now(),
        ),
      );
    }
    return expenses;
  }

  /// 외화 환율 — 모임 기본 통화면 모임 기본 환율, 아니면 비워 두고 엔진의
  /// 결제일 환율(추정)로 계산한다(직접 입력 시트와 같은 규칙).
  double? _rateFor(Party party, String currency) {
    if (currency == CurrencyCodes.krw) {
      return null;
    }
    return currency == party.currency ? party.defaultExchangeRate : null;
  }

  Future<void> _save(Party party) async {
    final List<Expense>? expenses = _buildExpenses(party);
    if (expenses == null || expenses.isEmpty) {
      return;
    }
    final PartyController controller = PartyScope.of(context);
    // 줄 수만큼 지출을 만들지만 저장은 `addExpenses` 한 번 — parties.json은 1회만 쓴다.
    await controller.addExpenses(party: party, expenses: expenses);
    // 저장을 마쳤으면 이 모임의 메모 초안은 필요 없다 — 이탈 저장이 되살리지 않게 먼저 막는다.
    _completed = true;
    _saveTimer?.cancel();
    await controller.clearMemoDraft(widget.partyId);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(expenses.length);
  }

  @override
  Widget build(BuildContext context) {
    final Party? party = _party;
    if (party == null) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        appBar: _MemoTopBar(onBack: () => Navigator.of(context).maybePop()),
        body: Center(
          child: Text(
            '모임을 찾을 수 없습니다',
            style: AppTypography.body.copyWith(color: AppColors.textTertiary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _MemoTopBar(onBack: () => Navigator.of(context).maybePop()),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: <Widget>[
            if (_restoredDraft) ...<Widget>[
              DraftRestoreBanner(
                key: const Key('memo-draft-banner'),
                message: '작성 중이던 메모를 불러왔어요',
                clearKey: const Key('memo-draft-clear'),
                onClear: _clearDraft,
              ),
              const SizedBox(height: 10),
            ],
            _InputCard(
              controller: _input,
              onChanged: (_) => _reparse(),
              onPaste: _pasteFromClipboard,
              onExample: _fillExample,
            ),
            const SizedBox(height: 10),
            _PayerCard(
              party: party,
              payerId: _payerId,
              onChanged: (String? memberId) {
                setState(() {
                  _payerId = memberId;
                  _error = null;
                });
                _scheduleSave();
              },
            ),
            const SizedBox(height: 16),
            _ResultHeader(count: _drafts.length),
            const SizedBox(height: 10),
            if (_input.text.trim().isNotEmpty && _drafts.isEmpty)
              const _EmptyPreview()
            else
              for (final _MemoDraft draft in _drafts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _DraftCard(
                    key: Key('memo-row-${draft.lineNumber}'),
                    party: party,
                    draft: draft,
                    roundOptions: _roundOptions(party),
                    titleController: _titleControllers[draft.lineNumber]!,
                    amountController: _amountControllers[draft.lineNumber]!,
                    onTitleChanged: (String value) {
                      draft.title = value;
                      _scheduleSave();
                    },
                    onAmountChanged: (String value) {
                      draft.amount =
                          double.tryParse(value.replaceAll(',', '')) ?? 0;
                      setState(() => _error = null);
                      _scheduleSave();
                    },
                    onCurrencyChanged: (String currency) {
                      setState(() {
                        draft.currency = currency;
                        _error = null;
                      });
                      _scheduleSave();
                    },
                    onRoundChanged: (String? round) {
                      setState(() {
                        draft.roundLabel = round;
                      });
                      _scheduleSave();
                    },
                    onToggleMember: (String memberId) {
                      setState(() {
                        if (!draft.participantIds.remove(memberId)) {
                          draft.participantIds.add(memberId);
                        }
                        _error = null;
                      });
                      _scheduleSave();
                    },
                    onDelete: () {
                      setState(() {
                        _drafts = <_MemoDraft>[
                          for (final _MemoDraft item in _drafts)
                            if (item.lineNumber != draft.lineNumber) item,
                        ];
                        _error = null;
                      });
                      _scheduleSave();
                    },
                  ),
                ),
            if (_unparsed.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              _UnparsedCard(lines: _unparsed),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                key: const Key('memo-error'),
                style: AppTypography.caption.copyWith(color: AppColors.red),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _MemoBottomBar(
        count: _drafts.length,
        onSave: _drafts.isEmpty ? null : () => _save(party),
      ),
    );
  }

  /// 차수 후보 — 모임에 이미 있는 차수 + 다음 차수.
  List<String> _roundOptions(Party party) {
    final List<String> rounds = orderedRoundLabels(party.expenses);
    final String next = _nextRoundLabel(party)!;
    if (!rounds.contains(next)) {
      rounds.add(next);
    }
    return rounds;
  }

  /// 모임의 다음 차수 라벨(`5차`) — 차수가 하나도 없으면 `1차`.
  String? _nextRoundLabel(Party party) {
    final List<String> rounds = orderedRoundLabels(party.expenses);
    final int last = rounds.isEmpty
        ? 0
        : int.tryParse(
                RegExp(r'\d+').firstMatch(rounds.last)?.group(0) ?? '',
              ) ??
              0;
    return '${last + 1}차';
  }
}

// ── 입력 ────────────────────────────────────────────────────────────

class _InputCard extends StatelessWidget {
  const _InputCard({
    required this.controller,
    required this.onChanged,
    required this.onPaste,
    required this.onExample,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final Future<void> Function() onPaste;
  final VoidCallback onExample;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('메모 · 문자', style: AppTypography.titleSm),
              const Spacer(),
              Text(
                '한 줄 = 지출 1건',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('memo-input'),
            controller: controller,
            minLines: 5,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            style: AppTypography.body.copyWith(height: 1.6),
            onChanged: onChanged,
            decoration: const InputDecoration(
              hintText: '점심 식사 28000\n카페 12500\n택시 8400',
              hintMaxLines: 3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    key: const Key('memo-paste'),
                    onPressed: onPaste,
                    icon: const Icon(Icons.content_paste, size: 16),
                    label: const Text('클립보드 붙여넣기'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      backgroundColor: AppColors.card,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: AppTypography.label,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                key: const Key('memo-example'),
                onPressed: onExample,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(
                  '예시 불러오기',
                  style: AppTypography.label.copyWith(color: AppColors.primary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 결제자 ──────────────────────────────────────────────────────────

class _PayerCard extends StatelessWidget {
  const _PayerCard({
    required this.party,
    required this.payerId,
    required this.onChanged,
  });

  final Party party;
  final String? payerId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '결제자 — 고른 사람으로 모든 줄을 저장해요',
            style: AppTypography.captionSm.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _Pill(
                key: const Key('memo-payer-gonggeum'),
                label: '공금',
                selected: payerId == null,
                onTap: () => onChanged(null),
              ),
              for (final Member member in party.members)
                MemberChip(
                  key: Key('memo-payer-${member.id}'),
                  name: member.name,
                  isLeader: member.isLeader,
                  selected: payerId == member.id,
                  showExcludedLabel: false,
                  onTap: () => onChanged(member.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 미리보기 ────────────────────────────────────────────────────────

class _ResultHeader extends StatelessWidget {
  const _ResultHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(
            '읽은 지출',
            style: AppTypography.bodyStrong.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '$count',
            key: const Key('memo-count'),
            style: AppTypography.bodyStrong.copyWith(color: AppColors.primary),
          ),
          const Spacer(),
          Text(
            count == 0 ? '붙여넣으면 바로 읽어요' : '값을 눌러 고칠 수 있어요',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('읽은 지출이 없어요', style: AppTypography.titleSm),
          const SizedBox(height: 4),
          Text(
            '한 줄에 `이름 금액` 순서로 적어 주세요 · 예) 점심 식사 28000',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    super.key,
    required this.party,
    required this.draft,
    required this.roundOptions,
    required this.titleController,
    required this.amountController,
    required this.onTitleChanged,
    required this.onAmountChanged,
    required this.onCurrencyChanged,
    required this.onRoundChanged,
    required this.onToggleMember,
    required this.onDelete,
  });

  final Party party;
  final _MemoDraft draft;
  final List<String> roundOptions;
  final TextEditingController titleController;
  final TextEditingController amountController;
  final ValueChanged<String> onTitleChanged;
  final ValueChanged<String> onAmountChanged;
  final ValueChanged<String> onCurrencyChanged;
  final ValueChanged<String?> onRoundChanged;
  final ValueChanged<String> onToggleMember;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final String n = '${draft.lineNumber}';
    return AppCard(
      padding: const EdgeInsets.fromLTRB(13, 11, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('memo-title-$n'),
                  controller: titleController,
                  style: AppTypography.titleSm,
                  textInputAction: TextInputAction.done,
                  onChanged: onTitleChanged,
                  decoration: const InputDecoration(
                    hintText: '지출 이름',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: Key('memo-delete-$n'),
                onPressed: onDelete,
                tooltip: '이 줄 빼기',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('memo-amount-$n'),
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  textAlign: TextAlign.right,
                  style: AppTypography.numeric(
                    AppTypography.titleSm.copyWith(fontWeight: FontWeight.w800),
                  ),
                  onChanged: onAmountChanged,
                  decoration: InputDecoration(
                    hintText: '0',
                    isDense: true,
                    suffixText: draft.currency == CurrencyCodes.krw
                        ? '원'
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _MenuPill<String>(
                key: Key('memo-currency-$n'),
                label: _currencyLabel(draft.currency),
                items: <String>[
                  CurrencyCodes.krw,
                  CurrencyCodes.cny,
                  CurrencyCodes.jpy,
                  CurrencyCodes.twd,
                  CurrencyCodes.usd,
                ],
                selected: draft.currency,
                itemLabel: _currencyLabel,
                onSelected: (String? currency) {
                  if (currency != null) {
                    onCurrencyChanged(currency);
                  }
                },
              ),
              const SizedBox(width: 6),
              _MenuPill<String>(
                key: Key('memo-round-$n'),
                label: draft.roundLabel ?? '차수 없음',
                items: roundOptions,
                selected: draft.roundLabel,
                itemLabel: (String round) => round,
                extraItem: '차수 없음',
                onSelected: (String? round) => onRoundChanged(round),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              Text(
                '참여 ${draft.participantIds.length}명',
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  draft.raw,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFB0B8C1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: <Widget>[
              for (final Member member in party.members)
                MemberChip(
                  key: Key('memo-member-$n-${member.id}'),
                  name: member.name,
                  isLeader: member.isLeader,
                  compact: true,
                  selected: draft.participantIds.contains(member.id),
                  showExcludedLabel: false,
                  onTap: () => onToggleMember(member.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 읽지 못한 줄 — 앰버 안내(디자인 시스템 §4 「주의 문구」).
class _UnparsedCard extends StatelessWidget {
  const _UnparsedCard({required this.lines});

  final List<MemoUnparsedLine> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('memo-unparsed'),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        border: Border.all(color: AppColors.amberLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.warning_amber_rounded,
                size: 14,
                color: Color(0xFFE08A00),
              ),
              const SizedBox(width: 6),
              Text(
                '확인할 줄 ${lines.length}개',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.amberText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final MemoUnparsedLine line in lines)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${line.lineNumber}번째 줄 · ${line.raw}',
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      color: AppColors.amberText,
                    ),
                  ),
                  Text(
                    line.reason,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.amberText,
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

// ── 하단 CTA ────────────────────────────────────────────────────────

class _MemoBottomBar extends StatelessWidget {
  const _MemoBottomBar({required this.count, required this.onSave});

  final int count;
  final VoidCallback? onSave;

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
            key: const Key('memo-save'),
            onPressed: onSave,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.chipBg,
              foregroundColor: Colors.white,
              disabledForegroundColor: AppColors.textTertiary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: AppTypography.button,
            ),
            child: Text(count == 0 ? '지출 한 번에 추가' : '$count건 지출 한 번에 추가'),
          ),
        ),
      ),
    );
  }
}

// ── 작은 알약 · 메뉴 ────────────────────────────────────────────────

class _Pill extends StatelessWidget {
  const _Pill({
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: selected ? AppColors.primarySoft : AppColors.chipBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: AppTypography.label.copyWith(
                color: selected
                    ? AppColors.primaryDeep
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 통화·차수 고르는 알약 — 누르면 아래로 메뉴가 열린다.
class _MenuPill<T> extends StatelessWidget {
  const _MenuPill({
    super.key,
    required this.label,
    required this.items,
    required this.selected,
    required this.itemLabel,
    required this.onSelected,
    this.extraItem,
  });

  final String label;
  final List<T> items;
  final T? selected;
  final String Function(T item) itemLabel;
  final ValueChanged<T?> onSelected;

  /// 목록 끝에 붙는 `없음` 항목(값은 null).
  final String? extraItem;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<Object?>(
      tooltip: label,
      position: PopupMenuPosition.under,
      color: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (Object? value) {
        if (value == null) {
          onSelected(null);
        } else {
          onSelected(value as T);
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<Object?>>[
        for (final T item in items)
          PopupMenuItem<Object?>(
            value: item,
            child: Text(
              itemLabel(item),
              style: AppTypography.body.copyWith(
                color: item == selected
                    ? AppColors.primaryDeep
                    : AppColors.textPrimary,
              ),
            ),
          ),
        if (extraItem != null)
          PopupMenuItem<Object?>(
            value: null,
            child: Text(
              extraItem!,
              style: AppTypography.body.copyWith(
                color: selected == null
                    ? AppColors.primaryDeep
                    : AppColors.textSecondary,
              ),
            ),
          ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.chipBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: AppTypography.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.expand_more,
              size: 14,
              color: AppColors.textTertiary,
            ),
          ],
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

// ── 상단 바 ─────────────────────────────────────────────────────────

class _MemoTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _MemoTopBar({required this.onBack});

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
              key: const Key('memo-back'),
              onPressed: onBack,
              tooltip: '뒤로',
              icon: const Icon(
                Icons.chevron_left,
                size: 24,
                color: AppColors.textPrimary,
              ),
            ),
            Expanded(child: Text('메모 일괄 추가', style: AppTypography.titleSm)),
          ],
        ),
      ),
    );
  }
}

/// 홈처럼 모임을 아직 고르지 않은 곳에서 쓰는 모임 선택 시트.
Future<Party?> showMemoImportPartyPicker(
  BuildContext context,
  List<Party> parties,
) {
  return showModalBottomSheet<Party>(
    context: context,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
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
              Text('어느 모임에 넣을까요?', style: AppTypography.title),
              const SizedBox(height: 4),
              Text(
                '메모 지출을 붙일 모임을 고르세요',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              for (final Party party in parties)
                _PartyPickTile(
                  party: party,
                  onTap: () => Navigator.of(sheetContext).pop(party),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// 모임 선택 시트의 한 줄 — 이름 · 인원 · 지출 개수.
class _PartyPickTile extends StatelessWidget {
  const _PartyPickTile({required this.party, required this.onTap});

  final Party party;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('memo-pick-${party.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    party.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyStrong,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${party.memberCount}명 · 지출 ${party.expenses.length}개',
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
