import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';

// ── 환율 · 청구액 입력 ───────────────────────────────────────────────

/// 직접 입력 결과 - null이면 그 값을 건드리지 않는다.
class RateEdit {
  const RateEdit({this.rate, this.charge});

  final double? rate;
  final int? charge;
}

/// 환율·카드 청구액 입력 다이얼로그 - 화면 ④의 `직접 입력`.
///
/// 청구액을 넣으면 그 값이 환산을 덮어쓰고(`추정` 배지가 사라진다), 비워 두고 환율만
/// 넣으면 환율로 계산한다. 둘 다 비우면 저장하지 않는다.
class RateDialog extends StatefulWidget {
  const RateDialog({super.key, required this.expense, required this.party});

  final Expense expense;
  final Party party;

  static Future<RateEdit?> show(
    BuildContext context, {
    required Expense expense,
    required Party party,
  }) {
    return showDialog<RateEdit>(
      context: context,
      builder: (BuildContext context) =>
          RateDialog(expense: expense, party: party),
    );
  }

  @override
  State<RateDialog> createState() => RateDialogState();
}

class RateDialogState extends State<RateDialog> {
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
    Navigator.of(context).pop(RateEdit(rate: rate, charge: charge));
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
