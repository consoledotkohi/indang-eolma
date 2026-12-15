import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// 참여자 토글 칩 — 이름 첫 글자 아바타 + 이름(+`총무`/`제외` 라벨).
///
/// 시안 규칙(디자인 시스템 §4 「인원 칩」):
/// - 선택: `primarySoft` 배경 + `primaryDeep` 글자 + `primary` 아바타
/// - 미선택(뺀 사람): 점선 테두리 + 회색 글자 + `제외` 라벨
/// - 총무: 금색 아바타에 왕관
class MemberChip extends StatelessWidget {
  const MemberChip({
    super.key,
    required this.name,
    this.selected = true,
    this.isLeader = false,
    this.compact = false,
    this.trailingLabel,
    this.showExcludedLabel = true,
    this.onTap,
    this.onLongPress,
  });

  /// 화면에 보이는 이름.
  final String name;

  /// 이 차수/지출에 포함됐는지. `false`면 `제외` 상태로 그린다.
  final bool selected;

  /// 총무면 금색 왕관 아바타와 `총무` 라벨을 붙인다.
  final bool isLeader;

  /// 지출 카드 안에서는 높이 27 · 아바타 21로 줄인다.
  final bool compact;

  /// 이름 뒤에 붙는 작은 라벨(`제외` 등). 기본은 [selected]가 false일 때 `제외`.
  final String? trailingLabel;

  /// 미선택일 때 `제외` 라벨을 붙일지. 단일 선택(결제자) 칩에서는 끈다.
  final bool showExcludedLabel;

  /// 칩을 눌렀을 때(포함/제외 토글).
  final VoidCallback? onTap;

  /// 길게 눌렀을 때(총무 변경).
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final double height = compact ? 27 : 32;
    final double avatarSize = compact ? 21 : 24;
    final BorderRadius borderRadius = BorderRadius.circular(height / 2);
    final bool excluded = !selected;

    final Color background = selected
        ? AppColors.primarySoft
        : const Color(0xFFF7F8FA);
    final Color foreground = selected
        ? AppColors.primaryDeep
        : const Color(0xFFB0B8C1);
    final Color avatarBackground = selected
        ? (isLeader ? AppColors.gold : AppColors.primary)
        : const Color(0xFFE9EDF1);
    final Color avatarForeground = selected
        ? Colors.white
        : const Color(0xFF98A1AB);
    final String? label =
        trailingLabel ?? (excluded && showExcludedLabel ? '제외' : null);

    final Widget content = Container(
      height: height,
      padding: EdgeInsets.only(left: compact ? 3 : 4, right: compact ? 9 : 11),
      decoration: BoxDecoration(color: background, borderRadius: borderRadius),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Avatar(
            size: avatarSize,
            background: avatarBackground,
            foreground: avatarForeground,
            isLeader: isLeader,
            initial: name.isEmpty ? '?' : name.substring(0, 1),
          ),
          const SizedBox(width: 5),
          Text(
            name,
            style: (compact ? AppTypography.captionSm : AppTypography.label)
                .copyWith(color: foreground),
          ),
          if (isLeader) ...<Widget>[
            const SizedBox(width: 3),
            Text(
              '총무',
              style: AppTypography.captionSm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: selected
                    ? const Color(0xFF4E7FC0)
                    : AppColors.textTertiary,
              ),
            ),
          ],
          if (label != null) ...<Widget>[
            const SizedBox(width: 3),
            Text(
              label,
              style: AppTypography.captionSm.copyWith(
                fontSize: 9.5,
                color: const Color(0xFFB0B8C1),
              ),
            ),
          ],
        ],
      ),
    );

    final Widget painted = excluded
        ? CustomPaint(
            foregroundPainter: _DashedBorderPainter(
              color: const Color(0xFFDFE4EA),
              radius: height / 2,
            ),
            child: content,
          )
        : content;

    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          splashColor: AppColors.primarySoft,
          highlightColor: AppColors.primarySoft,
          onTap: onTap,
          onLongPress: onLongPress,
          child: painted,
        ),
      ),
    );
  }
}

/// `+ 추가` 칩 — 흰 배경 + 점선 테두리.
class AddMemberChip extends StatelessWidget {
  const AddMemberChip({
    super.key,
    this.label = '+ 추가',
    this.onTap,
    this.compact = false,
  });

  /// 칩 문구.
  final String label;

  /// 눌렀을 때 동작.
  final VoidCallback? onTap;

  /// 지출 카드 안에서 쓰는 축소 크기.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double height = compact ? 27 : 32;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(height / 2),
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _DashedBorderPainter(
            color: const Color(0xFFD8DEE5),
            radius: height / 2,
            strokeWidth: 1.5,
          ),
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: AppTypography.label.copyWith(
                    color: AppColors.textTertiary,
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

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.size,
    required this.background,
    required this.foreground,
    required this.isLeader,
    required this.initial,
  });

  final double size;
  final Color background;
  final Color foreground;
  final bool isLeader;
  final String initial;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: isLeader
          ? SvgPicture.asset(
              'assets/icons/crown.svg',
              width: size * 0.58,
              height: size * 0.58,
            )
          : Text(
              initial,
              style: AppTypography.captionSm.copyWith(
                fontSize: size * 0.38,
                fontWeight: FontWeight.w800,
                color: foreground,
              ),
            ),
    );
  }
}

/// 점선 테두리 — 미선택 칩과 `+ 추가` 칩에 쓴다.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = 1,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  /// 점 길이와 간격(px).
  static const double _dash = 4;
  static const double _gap = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double next = math.min(distance + _dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
