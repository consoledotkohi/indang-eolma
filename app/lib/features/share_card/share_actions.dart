import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/share/settlement_sharer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

// ── 하단 버튼 ────────────────────────────────────────────────────────

class ShareTip extends StatelessWidget {
  const ShareTip({super.key, required this.isToss});

  /// 토스 미니앱 빌드 - 카톡 대신 토스 공유 시트를 쓴다.
  final bool isToss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(
            Icons.info_outline,
            size: 12,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              isToss
                  ? '공유하기로 보내거나, 이미지를 저장해 붙여 넣을 수 있어요'
                  : '카톡으로 바로 보내거나, 이미지를 저장해 붙여 넣을 수 있어요',
              style: AppTypography.captionSm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ShareButtons extends StatelessWidget {
  const ShareButtons({
    super.key, required this.saving,
    required this.sharing,
    required this.isToss,
    required this.onShareKakao,
    required this.onSaveImage,
    required this.onCopyText,
  });

  final bool saving;
  final bool sharing;

  /// 토스 미니앱 빌드 - 공유 버튼 문구·색을 토스 공유 시트에 맞춘다.
  final bool isToss;

  final VoidCallback onShareKakao;
  final VoidCallback onSaveImage;
  final VoidCallback onCopyText;

  /// 카톡 공유 버튼 색 - 카카오 브랜드 노랑(검정 글자).
  static const Color _kakaoYellow = Color(0xFFFEE500);
  static const Color _kakaoInk = Color(0xFF191600);

  @override
  Widget build(BuildContext context) {
    final bool busy = saving || sharing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                key: const Key('share-kakao'),
                onPressed: busy ? null : onShareKakao,
                style: FilledButton.styleFrom(
                  // 토스 빌드는 카카오 브랜드 노랑 대신 앱 기본 파랑을 쓴다.
                  backgroundColor: isToss ? AppColors.primary : _kakaoYellow,
                  foregroundColor: isToss ? Colors.white : _kakaoInk,
                  disabledBackgroundColor: isToss
                      ? const Color(0xFFBBD5FB)
                      : const Color(0xFFFFF3A8),
                  disabledForegroundColor: isToss
                      ? const Color(0xCCFFFFFF)
                      : const Color(0x99191600),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 15.5),
                ),
                icon: Icon(
                  isToss ? Icons.ios_share_rounded : Icons.chat_bubble_rounded,
                  size: 18,
                ),
                label: Text(
                  isToss
                      ? (sharing ? '공유 창 여는 중' : '공유하기')
                      : (sharing ? '카카오톡 여는 중' : '카카오톡으로 공유'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const Key('share-save-image'),
                      onPressed: busy ? null : onSaveImage,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        backgroundColor: AppColors.card,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTypography.button.copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                      icon: const Icon(Icons.image_outlined, size: 17),
                      label: Text(saving ? '만드는 중' : '이미지 저장'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const Key('share-copy-text'),
                      onPressed: busy ? null : onCopyText,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        backgroundColor: AppColors.card,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTypography.button.copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                      icon: const Icon(Icons.content_copy, size: 15),
                      label: const Text('문구 복사'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── 카톡 공유가 안 될 때 ───────────────────────────────────────────

/// fallback 시트에서 고른 다음 동작.
enum ShareFallbackAction { copyText, saveImage }

/// 카톡 공유를 열지 못했을 때 띄우는 안내 - 이유별 문구와 다른 길(문구 복사·이미지).
class ShareFallbackSheet extends StatelessWidget {
  const ShareFallbackSheet({super.key, required this.outcome, required this.isToss});

  final ShareOutcome outcome;

  /// 토스 미니앱 빌드 - "브라우저" 대신 토스 공유 창 기준 안내를 쓴다.
  final bool isToss;

  static Future<ShareFallbackAction?> show(
    BuildContext context,
    ShareOutcome outcome, {
    required bool isToss,
  }) {
    return showModalBottomSheet<ShareFallbackAction>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) =>
          ShareFallbackSheet(outcome: outcome, isToss: isToss),
    );
  }

  String get _title => switch (outcome) {
    ShareOutcome.notInstalled => '카카오톡이 설치되어 있지 않아요',
    ShareOutcome.unsupported =>
      isToss ? '지금은 공유 창을 열 수 없어요' : '이 브라우저에서는 카톡 공유가 안 열려요',
    ShareOutcome.failed when isToss => '공유 창을 열지 못했어요',
    _ => '카카오톡 공유를 열지 못했어요',
  };

  String get _body => switch (outcome) {
    ShareOutcome.notInstalled =>
      '카카오톡을 설치한 뒤 다시 눌러 주세요.\n지금은 아래 방법으로도 보낼 수 있어요.',
    ShareOutcome.unsupported =>
      isToss
          ? '아래 방법으로 문구를 복사하거나 이미지로 저장해 보내 주세요.'
          : '휴대폰 카카오톡에서 열거나, 문구를 복사해 방에 붙여 넣어 주세요.',
    _ => '잠시 뒤 다시 눌러 보세요.\n아래 방법으로도 보낼 수 있어요.',
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
        child: Column(
          key: const Key('share-fallback'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppColors.chipBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chat_bubble_rounded,
                    size: 17,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(_title, style: AppTypography.titleSm)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _body,
              style: AppTypography.captionSm.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                key: const Key('share-fallback-copy'),
                onPressed: () =>
                    Navigator.of(context).pop(ShareFallbackAction.copyText),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 14.5),
                ),
                icon: const Icon(Icons.content_copy, size: 16),
                label: const Text('정산 문구 복사'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const Key('share-fallback-save'),
                onPressed: () =>
                    Navigator.of(context).pop(ShareFallbackAction.saveImage),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  backgroundColor: AppColors.chipBg,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 14),
                ),
                icon: const Icon(Icons.image_outlined, size: 17),
                label: const Text('이미지 저장'),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 44,
              child: TextButton(
                key: const Key('share-fallback-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  '닫기',
                  style: AppTypography.label.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ShareNoticeCard extends StatelessWidget {
  const ShareNoticeCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        border: Border.all(color: AppColors.amberLine),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 14,
              color: Color(0xFFE08A00),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTypography.caption.copyWith(
                fontSize: 11.5,
                color: AppColors.amberText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
