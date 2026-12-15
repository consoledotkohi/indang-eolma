import 'package:material_ui/material_ui.dart';

import '../../core/engine/settlement_engine.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/exchange_rates.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/status_badge.dart';

/// 홈의 진행 중 모임 카드 — 시안 ①의 `mcard`.
///
/// 총 지출과 "내 정산"을 [SettlementEngine]으로 그때그때 계산한다. 앱은 모임의
/// 총무를 사용자로 보고, 총무의 순액을 `내가 받을 돈` / `내가 보낼 돈`으로 보여 준다.
class PartySummaryCard extends StatelessWidget {
  const PartySummaryCard({super.key, required this.party, this.onTap});

  /// 카드에 그릴 모임.
  final Party party;

  /// 카드를 눌렀을 때(모임 상세로 이동).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Map<String, double> rates = ExchangeRates.forParty(party);
    final SettlementResult result = SettlementEngine.calculate(
      party: party,
      paymentRates: rates,
      settlementRates: rates,
    );
    final Member? leader = _leaderOf(party);
    final MemberBalance? balance = leader == null
        ? null
        : result.balanceOf(leader.id);
    final int net = balance?.netKrw ?? 0;

    final String myLabel = net > 0 ? '내가 받을 돈' : (net < 0 ? '내가 보낼 돈' : '내 정산');
    final Color myValueColor = net > 0
        ? AppColors.primary
        : (net < 0 ? AppColors.red : AppColors.textSecondary);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F7FF),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  _iconFor(party),
                  size: 22,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      party.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleSm,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _metaLine(party),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textTertiary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const StatusBadge(label: '정산 중'),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 13),
            padding: const EdgeInsets.only(top: 13),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _StatColumn(
                    label: '총 지출',
                    value: formatWon(result.totalSpentKrw),
                    valueColor: AppColors.textPrimary,
                  ),
                ),
                Container(
                  width: 1,
                  height: 34,
                  color: AppColors.divider,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                ),
                Expanded(
                  child: _StatColumn(
                    label: myLabel,
                    value: formatWon(net.abs()),
                    valueColor: myValueColor,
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

/// 완료 목록의 한 줄 — 시안 ①의 `drow`.
class SettledPartyRow extends StatelessWidget {
  const SettledPartyRow({super.key, required this.party, this.onTap});

  /// 완료된 모임.
  final Party party;

  /// 줄을 눌렀을 때.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final DateTime settledAt = party.settledAt ?? party.createdAt;
    return InkWell(
      onTap: onTap,
      splashColor: AppColors.primarySoft,
      highlightColor: AppColors.primarySoft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: Icon(
                _iconFor(party),
                size: 19,
                color: const Color(0xFF5A6573),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    party.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyStrong.copyWith(fontSize: 14.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${party.memberCount}명 · ${formatDotDate(settledAt)} 정산 완료',
                    style: AppTypography.captionSm.copyWith(
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const StatusBadge(label: '완료', tone: BadgeTone.grey),
          ],
        ),
      ),
    );
  }
}

/// 두 칸 통계(라벨 + 금액) — 홈 카드와 상단 요약이 같은 모양을 쓴다.
class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTypography.captionSm.copyWith(
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.numeric(
            AppTypography.titleSm.copyWith(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
              letterSpacing: -0.5,
            ),
          ),
        ),
      ],
    );
  }
}

Member? _leaderOf(Party party) {
  if (party.members.isEmpty) {
    return null;
  }
  return party.leader ?? party.members.first;
}

/// 카드 메타 줄 — 인원이 3명 이하면 이름을, 많으면 인원수만 보여 준다.
String _metaLine(Party party) {
  final List<String> names = <String>[
    for (final Member member in party.members) member.name,
  ];
  final String counts = '${party.memberCount}명 · 지출 ${party.expenses.length}개';
  if (names.isEmpty) {
    return counts;
  }
  if (names.length <= 3) {
    return '${names.join(' · ')} · $counts';
  }
  return counts;
}

/// 모임 이름으로 고르는 아이콘 — 시안 ①의 여행·회식·바다·산 아이콘 자리.
IconData _iconFor(Party party) {
  final String title = party.title;
  if (title.contains('회식') || title.contains('술')) {
    return Icons.restaurant;
  }
  if (title.contains('제주') || title.contains('바다')) {
    return Icons.waves;
  }
  if (title.contains('워크숍') || title.contains('강릉') || title.contains('산')) {
    return Icons.landscape_outlined;
  }
  if (title.contains('여행') || title.contains('출장')) {
    return Icons.luggage_outlined;
  }
  return Icons.receipt_long_outlined;
}
