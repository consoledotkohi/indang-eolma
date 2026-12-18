import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';

// ── 절취선 그리기 ────────────────────────────────────────────────────

/// 종이 아래 톱니 절취선 - 시안 ⑤의 clip-path(8칸 · 9px)를 Path로 옮긴 것.
Path receiptPath(
  Size size, {
  double radius = 8,
  double depth = 9,
  int teeth = 8,
}) {
  final double w = size.width;
  final double h = size.height;
  final Path path = Path()
    ..moveTo(0, radius)
    ..quadraticBezierTo(0, 0, radius, 0)
    ..lineTo(w - radius, 0)
    ..quadraticBezierTo(w, 0, w, radius)
    ..lineTo(w, h - depth);
  final double step = w / teeth;
  for (int i = 0; i < teeth; i++) {
    final double right = w - step * i;
    final double left = w - step * (i + 1);
    path
      ..lineTo((right + left) / 2, h)
      ..lineTo(left, h - depth);
  }
  return path..close();
}

class TornPaperPainter extends CustomPainter {
  const TornPaperPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = receiptPath(size);
    // 종이 아래로 번지는 부드러운 그림자 - 톱니 모양을 그대로 따라간다.
    final Paint shadow = Paint()
      ..color = const Color(0x1F191F28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas
      ..drawPath(path.shift(const Offset(0, 3)), shadow)
      ..drawPath(path, Paint()..color = AppColors.card);
  }

  @override
  bool shouldRepaint(covariant TornPaperPainter oldDelegate) => false;
}

class TornPaperClipper extends CustomClipper<Path> {
  const TornPaperClipper();

  @override
  Path getClip(Size size) => receiptPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// 카드 폭 전체를 가로지르는 점선 절취선.
class DashedCutLine extends StatelessWidget {
  const DashedCutLine({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return CustomPaint(
            size: Size(constraints.maxWidth, 1),
            painter: const DashPainter(
              color: Color(0xFFDFE4EA),
              dash: 4,
              gap: 4,
            ),
          );
        },
      ),
    );
  }
}

/// 항목과 금액 사이를 잇는 점선.
class DottedLine extends StatelessWidget {
  const DottedLine({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1,
      child: CustomPaint(
        painter: DashPainter(color: Color(0xFFE6EAEE), dash: 3, gap: 3),
        child: SizedBox.expand(),
      ),
    );
  }
}

class DashPainter extends CustomPainter {
  const DashPainter({
    required this.color,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset((x + dash).clamp(0, size.width), size.height / 2),
        paint,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant DashPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dash != dash ||
      oldDelegate.gap != gap;
}
