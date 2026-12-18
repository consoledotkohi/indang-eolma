import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/scan/scan_draft.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/member_chip.dart';

/// 품목 수정 시트의 결과 — 지우기면 [deleted]가 true다.
class ScanItemEdit {
  const ScanItemEdit({
    required this.name,
    required this.quantity,
    required this.unitAmount,
    this.deleted = false,
  });

  /// 이름.
  final String name;

  /// 수량.
  final int quantity;

  /// 단가(결제 통화).
  final double unitAmount;

  /// 삭제 여부.
  final bool deleted;
}

/// 품목 수정 시트 — 이름 · 수량 · 단가를 한곳에서 고치고 지운다.
///
/// 줄에서 바로 고칠 수 있는 값(이름·줄 금액)은 인라인으로 두고, 수량과 단가처럼
/// 오타가 나기 쉬운 값은 이 시트에서 숫자 키패드로 받는다.
class ScanItemSheet extends StatefulWidget {
  const ScanItemSheet({super.key, required this.item, required this.currency});

  /// 고칠 품목.
  final ScanDraftItem item;

  /// 결제 통화 코드(단가 접미사).
  final String currency;

  /// 시트를 열고 결과를 돌려준다(닫으면 null).
  static Future<ScanItemEdit?> show(
    BuildContext context, {
    required ScanDraftItem item,
    required String currency,
  }) {
    return showModalBottomSheet<ScanItemEdit>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      barrierColor: const Color(0x66191F28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) =>
          ScanItemSheet(item: item, currency: currency),
    );
  }

  @override
  State<ScanItemSheet> createState() => _ScanItemSheetState();
}

class _ScanItemSheetState extends State<ScanItemSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item.name,
  );
  late final TextEditingController _unit = TextEditingController(
    text: formatDecimal(widget.item.unitAmount),
  );
  late int _quantity = widget.item.quantity;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  double get _unitValue =>
      double.tryParse(_unit.text.trim().replaceAll(',', '')) ?? 0;

  void _apply() {
    Navigator.of(context).pop(
      ScanItemEdit(
        name: _name.text.trim(),
        quantity: _quantity,
        unitAmount: _unitValue < 0 ? 0 : _unitValue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('품목 수정', style: AppTypography.title),
              const SizedBox(height: 16),
              const _SheetLabel('품목명'),
              TextField(
                key: const Key('scan-item-edit-name'),
                controller: _name,
                autofocus: true,
                style: AppTypography.titleSm,
                decoration: const InputDecoration(hintText: '예: 아메리카노 2잔'),
              ),
              const SizedBox(height: 14),
              const _SheetLabel('수량'),
              Row(
                children: <Widget>[
                  _StepButton(
                    key: const Key('scan-item-edit-qty-minus'),
                    icon: Icons.remove,
                    onTap: _quantity <= 1
                        ? null
                        : () => setState(() => _quantity -= 1),
                  ),
                  Container(
                    width: 56,
                    height: 40,
                    alignment: Alignment.center,
                    child: Text(
                      '$_quantity',
                      key: const Key('scan-item-edit-qty'),
                      style: AppTypography.numeric(
                        AppTypography.titleSm.copyWith(fontSize: 15),
                      ),
                    ),
                  ),
                  _StepButton(
                    key: const Key('scan-item-edit-qty-plus'),
                    icon: Icons.add,
                    onTap: _quantity >= 99
                        ? null
                        : () => setState(() => _quantity += 1),
                  ),
                  const Spacer(),
                  Text(
                    '줄 합계 ${formatMoney(_unitValue * _quantity, widget.currency)}',
                    key: const Key('scan-item-edit-line-total'),
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11.5,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SheetLabel('단가 (${widget.currency})'),
              TextField(
                key: const Key('scan-item-edit-unit'),
                controller: _unit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                style: AppTypography.titleSm,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: '예: 9,000',
                  suffixText: widget.currency == CurrencyCodes.krw
                      ? '원'
                      : widget.currency,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  TextButton(
                    key: const Key('scan-item-edit-delete'),
                    onPressed: () => Navigator.of(context).pop(
                      const ScanItemEdit(
                        name: '',
                        quantity: 1,
                        unitAmount: 0,
                        deleted: true,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.red,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 44),
                    ),
                    child: Text(
                      '품목 삭제',
                      style: AppTypography.label.copyWith(color: AppColors.red),
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 132,
                    height: 50,
                    child: FilledButton(
                      key: const Key('scan-item-edit-apply'),
                      onPressed: _apply,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTypography.button,
                      ),
                      child: const Text('적용'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 품목 참여자 시트 — 인원 칩으로 이 품목을 나눌 사람만 남긴다.
class ScanParticipantSheet extends StatefulWidget {
  const ScanParticipantSheet({
    super.key,
    required this.title,
    required this.members,
    required this.selected,
  });

  /// 시트 제목(품목 이름).
  final String title;

  /// 모임 참여자.
  final List<Member> members;

  /// 지금 선택된 참여자 id.
  final List<String> selected;

  /// 시트를 열고 고른 참여자 id를 돌려준다(닫으면 null).
  static Future<List<String>?> show(
    BuildContext context, {
    required String title,
    required List<Member> members,
    required List<String> selected,
  }) {
    return showModalBottomSheet<List<String>>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => ScanParticipantSheet(
        title: title,
        members: members,
        selected: selected,
      ),
    );
  }

  @override
  State<ScanParticipantSheet> createState() => _ScanParticipantSheetState();
}

class _ScanParticipantSheetState extends State<ScanParticipantSheet> {
  late Set<String> _selected = <String>{...widget.selected};

  @override
  Widget build(BuildContext context) {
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
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('나눌 사람', style: AppTypography.title),
            const SizedBox(height: 4),
            Text(
              widget.title,
              style: AppTypography.caption.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final Member member in widget.members)
                  MemberChip(
                    key: Key('scan-item-split-member-${member.id}'),
                    name: member.name,
                    isLeader: member.isLeader,
                    selected: _selected.contains(member.id),
                    onTap: () => setState(() {
                      if (_selected.contains(member.id)) {
                        _selected.remove(member.id);
                      } else {
                        _selected.add(member.id);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                TextButton(
                  key: const Key('scan-item-split-all-members'),
                  onPressed: () => setState(() {
                    _selected = <String>{
                      for (final Member member in widget.members) member.id,
                    };
                  }),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 44),
                  ),
                  child: Text(
                    '전원',
                    style: AppTypography.label.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 132,
                  height: 50,
                  child: FilledButton(
                    key: const Key('scan-item-split-apply'),
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_selected.toList()),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.chipBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: AppTypography.button,
                    ),
                    child: Text('적용 ${_selected.length}명'),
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

/// 가게 이름(지출명) 고치기 다이얼로그.
class ScanStoreNameDialog extends StatefulWidget {
  const ScanStoreNameDialog({super.key, required this.initial});

  /// 지금 이름.
  final String initial;

  /// 다이얼로그를 열고 새 이름을 돌려준다(취소하면 null).
  static Future<String?> show(BuildContext context, String initial) {
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) => ScanStoreNameDialog(initial: initial),
    );
  }

  @override
  State<ScanStoreNameDialog> createState() => _ScanStoreNameDialogState();
}

class _ScanStoreNameDialogState extends State<ScanStoreNameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial,
  );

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
      title: Text('가게 이름', style: AppTypography.title),
      content: TextField(
        key: const Key('scan-review-store-name'),
        controller: _name,
        autofocus: true,
        style: AppTypography.body,
        decoration: const InputDecoration(hintText: '예: 투썸플레이스'),
        onSubmitted: (String value) => Navigator.of(context).pop(value),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          key: const Key('scan-review-store-save'),
          onPressed: () => Navigator.of(context).pop(_name.text),
          child: const Text('저장'),
        ),
      ],
    );
  }
}

/// 한 줄 옵션 고르기(결제자 · 차수 · 통화) — 값과 화면 라벨을 함께 받는다.
class ScanOptionPicker {
  const ScanOptionPicker._();

  /// 옵션 목록을 시트로 띄우고 고른 값을 돌려준다.
  static Future<String?> show(
    BuildContext context, {
    required String title,
    required List<(String, String)> options,
    String? selected,
    bool Function(String value)? enabled,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) {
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
                Text(title, style: AppTypography.title),
                const SizedBox(height: 8),
                for (final (String value, String label) option in options)
                  InkWell(
                    key: Key('scan-option-${option.$1}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: enabled != null && !enabled(option.$1)
                        ? null
                        : () => Navigator.of(context).pop(option.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              option.$2,
                              style: option.$1 == selected
                                  ? AppTypography.bodyStrong.copyWith(
                                      color: AppColors.primaryDeep,
                                    )
                                  : AppTypography.body,
                            ),
                          ),
                          if (option.$1 == selected)
                            const Icon(
                              Icons.check,
                              size: 18,
                              color: AppColors.primary,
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

/// 2단계 확정 시트 — 저장 전 마지막 확인(가게명 · 합계 · 나누는 방식).
class ScanConfirmSheet extends StatelessWidget {
  const ScanConfirmSheet({
    super.key,
    required this.draft,
    required this.payerLabel,
  });

  /// 확정할 검수 상태.
  final ScanDraft draft;

  /// 결제자 라벨(`공금` 또는 이름).
  final String payerLabel;

  /// 시트를 열고 저장 의사를 받는다(true면 저장).
  static Future<bool> show(
    BuildContext context, {
    required ScanDraft draft,
    required String payerLabel,
  }) async {
    final bool? result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) =>
          ScanConfirmSheet(draft: draft, payerLabel: payerLabel),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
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
            Text('이 내역을 추가할까요?', style: AppTypography.title),
            const SizedBox(height: 14),
            _ConfirmRow('가게', draft.storeName.trim()),
            _ConfirmRow(
              '합계',
              draft.isKrw
                  ? formatWon(draft.krwTotal)
                  : '${formatMoney(draft.total, draft.currency)} · '
                        '${formatWon(draft.krwTotal)}',
            ),
            _ConfirmRow('1인', formatWon(draft.perHeadKrw)),
            _ConfirmRow('결제자', payerLabel),
            _ConfirmRow('차수', draft.roundLabel),
            _ConfirmRow(
              '나누기',
              draft.itemized
                  ? '품목별 · ${draft.participantCount}명'
                  : '전체 엔빵 · ${draft.participantCount}명',
            ),
            const SizedBox(height: 6),
            Text(
              draft.itemized
                  ? '품목은 지출 안에 그대로 저장돼요.'
                  : '전체 엔빵은 품목 구분 없이 인원수로 나눠 저장해요.',
              key: const Key('scan-review-confirm-note'),
              style: AppTypography.captionSm.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                SizedBox(
                  width: 104,
                  height: 50,
                  child: OutlinedButton(
                    key: const Key('scan-review-confirm-cancel'),
                    onPressed: () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.card,
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: AppTypography.button,
                    ),
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton(
                      key: const Key('scan-review-confirm-save'),
                      onPressed: () => Navigator.of(context).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTypography.button,
                      ),
                      child: const Text('저장'),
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

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: AppTypography.caption.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);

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

class _StepButton extends StatelessWidget {
  const _StepButton({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: AppColors.card,
          foregroundColor: AppColors.textSecondary,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Icon(icon, size: 17),
      ),
    );
  }
}
