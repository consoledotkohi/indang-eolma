import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/scan/scan_draft.dart';
import '../../core/theme/app_colors.dart';
import 'scan_review_widgets.dart';

/// 품목 카드 - 머리(세그먼트) + 줄들 + `+ 품목 직접 추가`.
class ScanItemsCard extends StatelessWidget {
  const ScanItemsCard({
    super.key, required this.draft,
    required this.members,
    required this.nameController,
    required this.nameFocus,
    required this.amountController,
    required this.amountFocus,
    required this.onNameChanged,
    required this.onAmountChanged,
    required this.onEditItem,
    required this.onEditParticipants,
    required this.onToggleSplit,
    required this.onAddItem,
  });

  final ScanDraft draft;
  final List<Member> members;
  final TextEditingController Function(ScanDraftItem item) nameController;
  final FocusNode Function(ScanDraftItem item) nameFocus;
  final TextEditingController Function(ScanDraftItem item) amountController;
  final FocusNode Function(ScanDraftItem item) amountFocus;
  final void Function(int index, String value) onNameChanged;
  final void Function(int index, String value) onAmountChanged;
  final ValueChanged<int> onEditItem;
  final ValueChanged<int> onEditParticipants;
  final ValueChanged<bool> onToggleSplit;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D191F28),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          ScanItemsHeader(
            itemCount: draft.items.length,
            itemized: draft.itemized,
            onChanged: onToggleSplit,
          ),
          for (int i = 0; i < draft.items.length; i++) ...<Widget>[
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
            ScanItemRow(
              key: Key('scan-item-row-${draft.items[i].id}'),
              index: i,
              item: draft.items[i],
              members: members,
              currency: draft.currency,
              rate: draft.appliedRate,
              itemized: draft.itemized,
              nameController: nameController(draft.items[i]),
              nameFocus: nameFocus(draft.items[i]),
              amountController: amountController(draft.items[i]),
              amountFocus: amountFocus(draft.items[i]),
              onNameChanged: (String value) => onNameChanged(i, value),
              onAmountChanged: (String value) => onAmountChanged(i, value),
              onEdit: () => onEditItem(i),
              onEditParticipants: () => onEditParticipants(i),
            ),
          ],
          ScanAddItemRow(onTap: onAddItem),
        ],
      ),
    );
  }
}
