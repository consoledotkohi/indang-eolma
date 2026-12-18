import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/member_chip.dart';

// ── 참여자 · 차수 탭 ─────────────────────────────────────────────────

class LedgerParticipantsCard extends StatelessWidget {
  const LedgerParticipantsCard({
    super.key, required this.party,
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

class LedgerRoundTabs extends StatelessWidget {
  const LedgerRoundTabs({
    super.key, required this.rounds,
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
          LedgerRoundTab(
            key: const Key('round-tab-all'),
            label: '전체',
            count: totalCount,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final String round in rounds)
            LedgerRoundTab(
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

class LedgerRoundTab extends StatelessWidget {
  const LedgerRoundTab({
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

class LedgerEmptyExpenses extends StatelessWidget {
  const LedgerEmptyExpenses({super.key, required this.onAdd});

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

class LedgerRoundNote extends StatelessWidget {
  const LedgerRoundNote({super.key});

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
