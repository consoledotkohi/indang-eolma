import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// 검수 화면의 필수 안내 - 기획서 v1.1 「AI 인식 결과 확인」.
///
/// 문구는 임의로 줄이지 않는다. 인식 결과로 바로 저장하지 않고 반드시 사용자가
/// 금액·품목을 확인하게 하는 것이 이 화면의 존재 이유다.
const String scanReviewNotice = '※ 스캔 결과는 정확하지 않을 수 있으니 금액과 품목을 꼭 확인해 주세요.';

/// 같은 문구를 두 줄로 나눠 그릴 때의 조각 - 이어 붙이면 [scanReviewNotice]와 같다.
///
/// 한 Text로 두면 마지막 `세요.`만 다음 줄로 떨어져 읽기 나빠서, 뜻이 끊기는 자리에서
/// 줄을 나눈다. 문구 자체는 바꾸지 않는다.
const List<String> scanReviewNoticeLines = <String>[
  '※ 스캔 결과는 정확하지 않을 수 있으니',
  '금액과 품목을 꼭 확인해 주세요.',
];

/// 안내 배너의 두 번째 줄 - 어디를 어떻게 고치는지.
const String scanReviewNoticeHint = '값을 눌러 바로 고칠 수 있어요 · 확인 전에는 저장되지 않아요';

/// 상단 영수증 미리보기 카드 - 썸네일 · 가게명(지출명) · 금액·참여 · 전송 배지.
class ReceiptPreviewCard extends StatelessWidget {
  const ReceiptPreviewCard({
    super.key,
    required this.storeName,
    required this.itemCount,
    required this.totalText,
    required this.participantCount,
    required this.onEditStoreName,
    this.imageBytes,
    this.serverSentMimeType,
  });

  /// 가게 이름(지출명).
  final String storeName;

  /// 인식된 품목 수.
  final int itemCount;

  /// `100 CNY` 같은 결제 통화 금액.
  final String totalText;

  /// 참여 인원 수.
  final int participantCount;

  /// 가게 이름 고치기 - 제목을 누르면 열린다.
  final VoidCallback onEditStoreName;

  /// 스캔한 사진(EXIF 제거본). 없으면 영수증 그림으로 대신한다.
  final Uint8List? imageBytes;

  /// 실제로 프록시로 보낸 사진의 형식. 샘플 모드(서버 전송 없음)면 null.
  final String? serverSentMimeType;

  @override
  Widget build(BuildContext context) {
    final String title =
        '${storeName.trim().isEmpty ? '영수증' : storeName.trim()} 영수증';
    return Container(
      padding: const EdgeInsets.all(13),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 66,
            height: 82,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: imageBytes == null
                  ? const CustomPaint(painter: _ReceiptThumbPainter())
                  : Image.memory(
                      imageBytes!,
                      width: 66,
                      height: 82,
                      fit: BoxFit.cover,
                      // 사진을 못 읽는 환경(테스트·손상된 파일)에서는 그림으로 돌아간다.
                      errorBuilder: (
                        BuildContext context,
                        Object error,
                        StackTrace? stack,
                      ) => const CustomPaint(painter: _ReceiptThumbPainter()),
                    ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GestureDetector(
                  key: const Key('scan-review-store'),
                  onTap: onEditStoreName,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          '$title · $itemCount품목',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleSm.copyWith(
                            fontSize: 14.5,
                            letterSpacing: -0.44,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.edit_outlined,
                        size: 13,
                        color: Color(0xFFB0B8C1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$totalText · 방금 스캔 · $participantCount명',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 8),
                if (serverSentMimeType == null)
                  const _SampleBadge()
                else
                  _SecureBadge(
                    exifStripped: serverSentMimeType == 'image/jpeg',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `EXIF 제거 · 암호화 전송 완료` 배지 - 사진이 기기 밖으로 나갈 때 무엇을 지웠는지.
///
/// 실제로 사진을 보내 파싱했을 때만 띄운다. 보낸 사진이 JPEG가 아니면(브라우저에서
/// 고른 PNG·WebP) EXIF를 지우는 단계를 거치지 않으므로 그 부분은 말하지 않는다.
class _SecureBadge extends StatelessWidget {
  const _SecureBadge({required this.exifStripped});

  /// 보낸 사진이 JPEG라 EXIF·위치 정보를 떼었는지.
  final bool exifStripped;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7F1),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.lock_outline, size: 10, color: AppColors.greenDeep),
          const SizedBox(width: 4),
          Text(
            exifStripped ? 'EXIF 제거 · 암호화 전송 완료' : '암호화 전송 완료',
            style: AppTypography.captionSm.copyWith(
              fontSize: 10.5,
              color: AppColors.greenDeep,
            ),
          ),
        ],
      ),
    );
  }
}

/// `샘플 영수증 · 서버 전송 없음` 배지 - 프록시 없이 화면만 보는 중임을 밝힌다.
///
/// 샘플은 서버로 아무것도 나가지 않으므로 전송 배지를 흐리지 않고, 색과 문구를
/// 비켜 두어 "내 사진이 이미 전송됐다"고 오해하지 않게 한다.
class _SampleBadge extends StatelessWidget {
  const _SampleBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.chipBg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.receipt_long_outlined,
            size: 10,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 4),
          Text(
            '예시 영수증 · 서버 전송 없음',
            key: const Key('scan-review-sample-badge'),
            style: AppTypography.captionSm.copyWith(
              fontSize: 10.5,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 영수증 종이 썸네일 - 시안의 `thumb`(베이지 배경 + 톱니 종이)를 그대로 그린다.
///
/// 사진을 아직 고르지 않은 데모에서도 "영수증을 스캔했다"는 맥락이 보이게 하는 그림이며,
/// 브랜드 캐릭터가 아니라 아이콘 대용 도형이다.
class _ReceiptThumbPainter extends CustomPainter {
  const _ReceiptThumbPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect box = Offset.zero & size;
    final RRect background = RRect.fromRectAndRadius(
      box,
      const Radius.circular(10),
    );
    canvas.save();
    canvas.clipRRect(background);
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFEFE8DE), Color(0xFFE4DACC)],
        ).createShader(box),
    );

    const double paperWidth = 44;
    const double paperHeight = 62;
    final Rect paper = Rect.fromCenter(
      center: box.center,
      width: paperWidth,
      height: paperHeight,
    );
    final Path path = Path()
      ..moveTo(paper.left, paper.top)
      ..lineTo(paper.right, paper.top)
      ..lineTo(paper.right, paper.bottom - 4);
    // 아래 톱니 - CSS clip-path 의 지그재그.
    final double step = paperWidth / 5;
    for (int i = 0; i < 5; i++) {
      final double x = paper.right - step * (i + 1);
      final double y = i.isEven ? paper.bottom : paper.bottom - 4;
      path.lineTo(x, y);
    }
    path
      ..lineTo(paper.left, paper.top)
      ..close();

    canvas.drawShadow(path, const Color(0x405A4628), 4, false);
    canvas.drawPath(path, Paint()..color = Colors.white);

    // 줄 - 시안의 종이 안 글줄.
    final List<double> widths = <double>[0.70, 1.0, 0.60, 1.0, 0.60, 1.0, 0.70];
    final List<double> heights = <double>[3.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5];
    const double padX = 5;
    const double padTop = 6;
    const double gap = 3.5;
    double y = paper.top + padTop;
    final double maxWidth = paperWidth - padX * 2;
    for (int i = 0; i < widths.length; i++) {
      final bool bold = i == 0 || i == widths.length - 1;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(paper.left + padX, y, maxWidth * widths[i], heights[i]),
          const Radius.circular(1),
        ),
        Paint()
          ..color = bold ? const Color(0xFFBFC6CE) : const Color(0xFFD9DEE4),
      );
      y += heights[i] + gap;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ReceiptThumbPainter oldDelegate) => false;
}
