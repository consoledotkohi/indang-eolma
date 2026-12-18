import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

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

/// 모임 선택 시트의 한 줄 - 이름 · 인원 · 지출 개수.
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
