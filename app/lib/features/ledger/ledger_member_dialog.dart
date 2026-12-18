import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// 참여자 이름 입력 다이얼로그 - 자기 컨트롤러를 스스로 정리한다.
class AddMemberDialog extends StatefulWidget {
  const AddMemberDialog({super.key});

  static Future<String?> show(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) => const AddMemberDialog(),
    );
  }

  @override
  State<AddMemberDialog> createState() => AddMemberDialogState();
}

class AddMemberDialogState extends State<AddMemberDialog> {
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
