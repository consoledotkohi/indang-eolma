import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

// ── 총무 계좌 편집 ───────────────────────────────────────────────────

/// 계좌 편집 결과 - null이면 취소, `account: null`이면 계좌 지우기.
class AccountDraft {
  const AccountDraft(this.account);

  final Account? account;
}

class AccountSheet extends StatefulWidget {
  const AccountSheet({super.key, required this.party});

  final Party party;

  static Future<AccountDraft?> show(BuildContext context, Party party) {
    return showModalBottomSheet<AccountDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => AccountSheet(party: party),
    );
  }

  @override
  State<AccountSheet> createState() => AccountSheetState();
}

class AccountSheetState extends State<AccountSheet> {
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
      AccountDraft(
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
                      Navigator.of(context).pop(const AccountDraft(null)),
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
