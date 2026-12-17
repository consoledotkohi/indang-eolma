import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/scan/scan_draft.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';

/// 검수 화면의 필수 안내 — 기획서 v1.1 「AI 인식 결과 확인」.
///
/// 문구는 임의로 줄이지 않는다. 인식 결과로 바로 저장하지 않고 반드시 사용자가
/// 금액·품목을 확인하게 하는 것이 이 화면의 존재 이유다.
const String scanReviewNotice = '※ 스캔 결과는 정확하지 않을 수 있으니 금액과 품목을 꼭 확인해 주세요.';

/// 같은 문구를 두 줄로 나눠 그릴 때의 조각 — 이어 붙이면 [scanReviewNotice]와 같다.
///
/// 한 Text로 두면 마지막 `세요.`만 다음 줄로 떨어져 읽기 나빠서, 뜻이 끊기는 자리에서
/// 줄을 나눈다. 문구 자체는 바꾸지 않는다.
const List<String> scanReviewNoticeLines = <String>[
  '※ 스캔 결과는 정확하지 않을 수 있으니',
  '금액과 품목을 꼭 확인해 주세요.',
];

/// 안내 배너의 두 번째 줄 — 어디를 어떻게 고치는지.
const String scanReviewNoticeHint = '값을 눌러 바로 고칠 수 있어요 · 확인 전에는 저장되지 않아요';

/// 상단 영수증 미리보기 카드 — 썸네일 · 가게명(지출명) · 금액·참여 · 전송 배지.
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

  /// 가게 이름 고치기 — 제목을 누르면 열린다.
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

/// `EXIF 제거 · 암호화 전송 완료` 배지 — 사진이 기기 밖으로 나갈 때 무엇을 지웠는지.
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

/// `샘플 영수증 · 서버 전송 없음` 배지 — 프록시 없이 화면만 보는 중임을 밝힌다.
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
            '샘플 영수증 · 서버 전송 없음',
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

/// 영수증 종이 썸네일 — 시안의 `thumb`(베이지 배경 + 톱니 종이)를 그대로 그린다.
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
    // 아래 톱니 — CSS clip-path 의 지그재그.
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

    // 줄 — 시안의 종이 안 글줄.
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

/// 필수 안내 배너 — 앰버 배경 + 경고 아이콘 + 두 줄.
class ScanNoticeBanner extends StatelessWidget {
  const ScanNoticeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('scan-review-notice'),
      margin: const EdgeInsets.only(top: 11),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amberLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: AppColors.amber,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String line in scanReviewNoticeLines)
                  Text(
                    line,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11.5,
                      height: 1.45,
                      color: AppColors.amberText,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  scanReviewNoticeHint,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFA0812F),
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

/// 품목 카드 머리 — `인식된 품목 3` + `품목별 / 전체 엔빵` 세그먼트.
class ScanItemsHeader extends StatelessWidget {
  const ScanItemsHeader({
    super.key,
    required this.itemCount,
    required this.itemized,
    required this.onChanged,
  });

  /// 인식된 품목 수.
  final int itemCount;

  /// 품목별로 나누는 중인지.
  final bool itemized;

  /// 세그먼트 변경.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Row(
        children: <Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                const TextSpan(text: '인식된 품목 '),
                TextSpan(
                  text: '$itemCount',
                  style: const TextStyle(color: Color(0xFFB0B8C1)),
                ),
              ],
            ),
            style: AppTypography.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          _SplitSegment(itemized: itemized, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _SplitSegment extends StatelessWidget {
  const _SplitSegment({required this.itemized, required this.onChanged});

  final bool itemized;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.chipBg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SegmentButton(
            key: const Key('scan-review-split-item'),
            label: '품목별',
            selected: itemized,
            onTap: () => onChanged(true),
          ),
          _SegmentButton(
            key: const Key('scan-review-split-all'),
            label: '전체 엔빵',
            selected: !itemized,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? AppColors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1A191F28),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppTypography.captionSm.copyWith(
            fontSize: 10.5,
            color: selected ? AppColors.textPrimary : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// 품목 1줄 — 이름·수량·금액 인라인 편집, 품목 참여자, 수정 시트 열기.
class ScanItemRow extends StatelessWidget {
  const ScanItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.members,
    required this.currency,
    required this.rate,
    required this.itemized,
    required this.nameController,
    required this.nameFocus,
    required this.amountController,
    required this.amountFocus,
    required this.onNameChanged,
    required this.onAmountChanged,
    required this.onEdit,
    required this.onEditParticipants,
  });

  /// 목록에서의 위치(키 접미사).
  final int index;

  /// 그릴 품목.
  final ScanDraftItem item;

  /// 모임 참여자(모임 순서).
  final List<Member> members;

  /// 결제 통화 코드.
  final String currency;

  /// 1 통화 단위당 원. 원화면 null.
  final double? rate;

  /// 품목별 분배인지(아니면 전체 엔빵 — 참여자 편집 불가).
  final bool itemized;

  /// 이름 입력 컨트롤러.
  final TextEditingController nameController;

  /// 이름 입력 포커스.
  final FocusNode nameFocus;

  /// 금액 입력 컨트롤러.
  final TextEditingController amountController;

  /// 금액 입력 포커스.
  final FocusNode amountFocus;

  /// 이름 변경.
  final ValueChanged<String> onNameChanged;

  /// 줄 금액 변경.
  final ValueChanged<String> onAmountChanged;

  /// 수정 시트 열기.
  final VoidCallback onEdit;

  /// 품목 참여자 고르기.
  final VoidCallback onEditParticipants;

  @override
  Widget build(BuildContext context) {
    final bool isKrw = currency == CurrencyCodes.krw;
    final int krw = rate == null
        ? item.lineAmount.round()
        : (item.lineAmount * rate!).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('scan-item-name-$index'),
                  controller: nameController,
                  focusNode: nameFocus,
                  textInputAction: TextInputAction.done,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 13.5,
                    letterSpacing: -0.27,
                    color: AppColors.textPrimary,
                  ),
                  cursorColor: AppColors.primary,
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    contentPadding: EdgeInsets.only(bottom: 2),
                    hintText: '품목 이름',
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Color(0xFFDCE6F5),
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: onNameChanged,
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onEdit,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7F9),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '×${item.quantity}',
                    key: Key('scan-item-qty-$index'),
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 72,
                child: TextField(
                  key: Key('scan-item-amount-$index'),
                  controller: amountController,
                  focusNode: amountFocus,
                  textAlign: TextAlign.right,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                  cursorColor: AppColors.primary,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    contentPadding: const EdgeInsets.only(bottom: 2),
                    suffixText: isKrw ? '원' : currency,
                    suffixStyle: AppTypography.captionSm.copyWith(
                      fontSize: 9.5,
                      color: AppColors.textTertiary,
                    ),
                    enabledBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Color(0xFFDCE6F5),
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: onAmountChanged,
                ),
              ),
              if (!isKrw) ...<Widget>[
                const SizedBox(width: 6),
                SizedBox(
                  width: 58,
                  child: Text(
                    formatWon(krw),
                    key: Key('scan-item-krw-$index'),
                    textAlign: TextAlign.right,
                    style: AppTypography.numeric(
                      AppTypography.captionSm.copyWith(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(
                width: 22,
                height: 22,
                child: IconButton(
                  key: Key('scan-item-edit-$index'),
                  onPressed: onEdit,
                  padding: EdgeInsets.zero,
                  tooltip: '품목 수정',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: nameFocus.hasFocus
                        ? AppColors.primary
                        : const Color(0xFFB0B8C1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GestureDetector(
            key: Key('scan-item-split-$index'),
            onTap: itemized ? onEditParticipants : null,
            behavior: HitTestBehavior.opaque,
            child: _ItemSplitLine(
              index: index,
              item: item,
              members: members,
              enabled: itemized,
            ),
          ),
        ],
      ),
    );
  }
}

/// 품목 참여자 줄 — 앞 글자 아바타 + `3명 나눔` / `현우 제외 · 2명 나눔`.
class _ItemSplitLine extends StatelessWidget {
  const _ItemSplitLine({
    required this.index,
    required this.item,
    required this.members,
    required this.enabled,
  });

  final int index;
  final ScanDraftItem item;
  final List<Member> members;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final List<Member> excluded = <Member>[
      for (final Member member in members)
        if (!item.participantIds.contains(member.id)) member,
    ];
    final bool hasExcluded = excluded.isNotEmpty;
    final String label = hasExcluded
        ? '${excluded.map((Member member) => member.name).join(', ')} 제외 · '
              '${item.participantIds.length}명 나눔'
        : '${item.participantIds.length}명 나눔';
    // 아바타는 모임 순서대로 최대 4명만 그린다(그 뒤는 +N).
    final List<Member> shown = members.take(4).toList();
    final int rest = members.length - shown.length;

    return Row(
      children: <Widget>[
        for (final Member member in shown)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: _MiniAvatar(
              name: member.name,
              excluded: !item.participantIds.contains(member.id),
            ),
          ),
        if (rest > 0)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Text(
              '+$rest',
              style: AppTypography.captionSm.copyWith(
                fontSize: 9.5,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            label,
            key: Key('scan-item-split-label-$index'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.captionSm.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: hasExcluded ? AppColors.primary : AppColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniAvatar extends StatelessWidget {
  const _MiniAvatar({required this.name, required this.excluded});

  final String name;
  final bool excluded;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 19,
      height: 19,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: excluded ? const Color(0xFFEDF0F3) : AppColors.primarySoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1),
        style: AppTypography.captionSm.copyWith(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0,
          color: excluded ? const Color(0xFFA8B0BA) : AppColors.primaryDeep,
        ),
      ),
    );
  }
}

/// `+ 품목 직접 추가` 줄.
class ScanAddItemRow extends StatelessWidget {
  const ScanAddItemRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('scan-review-add-item'),
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.add, size: 13, color: AppColors.textTertiary),
            const SizedBox(width: 5),
            Text(
              '품목 직접 추가',
              style: AppTypography.captionSm.copyWith(
                fontSize: 11.5,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 합계 카드 — 결제 통화 합계 · 원화 환산 · 1인 금액 · 환율 캡션.
class ScanTotalCard extends StatelessWidget {
  const ScanTotalCard({
    super.key,
    required this.total,
    required this.currency,
    required this.krwTotal,
    required this.rate,
    required this.perHeadKrw,
    required this.onPickCurrency,
  });

  /// 결제 통화 합계.
  final double total;

  /// 결제 통화 코드.
  final String currency;

  /// 원화 합계.
  final int krwTotal;

  /// 적용 환율(원화면 null).
  final double? rate;

  /// 1인 금액(원).
  final int perHeadKrw;

  /// 통화 고르기.
  final VoidCallback onPickCurrency;

  @override
  Widget build(BuildContext context) {
    final bool isKrw = currency == CurrencyCodes.krw;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D191F28),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: Text(
                  '합계 · 추정',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              const Spacer(),
              if (!isKrw) ...<Widget>[
                GestureDetector(
                  key: const Key('scan-review-currency'),
                  onTap: onPickCurrency,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        formatMoney(total, currency),
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 11.5,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.expand_more,
                        size: 12,
                        color: Color(0xFFB0B8C1),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '→',
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ),
                ),
              ],
              Text(
                formatWon(krwTotal),
                key: const Key('scan-review-total'),
                style: AppTypography.money,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _rateCaption(rate, currency),
                  key: const Key('scan-review-rate'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              Text(
                '1인 ${formatWon(perHeadKrw)}',
                key: const Key('scan-review-per-head'),
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11,
                  color: AppColors.primaryDeep,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// `1 CNY = 195.00원 · 결제일 환율` / `원화 결제 · 환율 없음`.
  static String _rateCaption(double? rate, String currency) {
    if (rate == null) {
      return '원화 결제 · 환율 없음';
    }
    return '1 $currency = ${formatRate(rate)}원 · 결제일 환율';
  }
}

/// 결제자 · 차수 · 참여 한 줄 카드.
class ScanMetaCard extends StatelessWidget {
  const ScanMetaCard({
    super.key,
    required this.payerLabel,
    required this.roundLabel,
    required this.participantCount,
    required this.onPickPayer,
    required this.onPickRound,
  });

  /// `공금` 또는 결제자 이름.
  final String payerLabel;

  /// 차수 라벨.
  final String roundLabel;

  /// 참여 인원 수.
  final int participantCount;

  /// 결제자 고르기.
  final VoidCallback onPickPayer;

  /// 차수 고르기.
  final VoidCallback onPickRound;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D191F28),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _MetaColumn(
              label: '결제자',
              value: payerLabel,
              onTap: onPickPayer,
              key: const Key('scan-review-payer'),
            ),
          ),
          const _MetaDivider(),
          Expanded(
            child: _MetaColumn(
              label: '차수',
              value: roundLabel,
              onTap: onPickRound,
              key: const Key('scan-review-round'),
            ),
          ),
          const _MetaDivider(),
          Expanded(
            child: _MetaColumn(
              label: '참여',
              value: '$participantCount명',
              alignEnd: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaColumn extends StatelessWidget {
  const _MetaColumn({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final Widget content = Row(
      mainAxisAlignment: alignEnd
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTypography.captionSm.copyWith(
            fontSize: 11,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.captionSm.copyWith(
              fontSize: 12.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (onTap != null) ...<Widget>[
          const SizedBox(width: 2),
          const Icon(Icons.expand_more, size: 13, color: Color(0xFFB0B8C1)),
        ],
      ],
    );
    if (onTap == null) {
      return content;
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}

class _MetaDivider extends StatelessWidget {
  const _MetaDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.divider,
    );
  }
}

/// 하단 — 환율 주의 문구(외화일 때만) + `취소 / 확인 · 이 내역 추가` 두 버튼.
class ScanBottomBar extends StatelessWidget {
  const ScanBottomBar({
    super.key,
    required this.showRateNote,
    required this.onCancel,
    required this.onConfirm,
    required this.busy,
  });

  /// 환율 주의 문구를 보일지(외화 결제).
  final bool showRateNote;

  /// 취소.
  final VoidCallback onCancel;

  /// 확인(2단계 확정의 1단계).
  final VoidCallback onConfirm;

  /// 저장 중인지 — 두 버튼을 잠근다.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x00F8F9FA), AppColors.bg],
          stops: <double>[0, 0.62],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showRateNote)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline,
                      size: 11,
                      color: Color(0xFFA0812F),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '※ 환율 변동·카드 수수료로 추정치이며 실제 청구액과 다를 수 있습니다.',
                      key: const Key('scan-review-rate-note'),
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                        color: const Color(0xFFA0812F),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: <Widget>[
              SizedBox(
                width: 104,
                height: 54,
                child: OutlinedButton(
                  key: const Key('scan-review-cancel'),
                  onPressed: busy ? null : onCancel,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    key: const Key('scan-review-confirm'),
                    onPressed: busy ? null : onConfirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: AppTypography.button,
                    ),
                    child: const Text('확인 · 이 내역 추가'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
