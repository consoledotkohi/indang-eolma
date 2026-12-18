import 'dart:typed_data';

import '../scan/receipt_image_picker.dart';
import 'toss_bridge.dart';

/// 토스 미니앱 빌드(`PLATFORM=toss`)의 영수증 사진 선택기.
///
/// 토스 WebView 안에서 SDK(`openCamera`·`fetchAlbumPhotos`)가 지원되면 그쪽으로
/// `base64: true, maxWidth: 1600` 사진을 받아 [PickedReceiptImage]로 넘긴다.
/// 일반 브라우저 미리보기처럼 SDK를 쓸 수 없거나 앱 버전이 낮으면 [fallback]
/// (기본 [PlatformReceiptImagePicker])으로 물러난다.
class TossReceiptImagePicker implements ReceiptImagePicker {
  TossReceiptImagePicker({required this.bridge, ReceiptImagePicker? fallback})
    : fallback = fallback ?? PlatformReceiptImagePicker();

  /// 토스 JS 브리지(테스트에서는 가짜 구현).
  final TossBridge bridge;

  /// 토스 SDK를 못 쓸 때 쓸 기존 선택기(`image_picker`).
  final ReceiptImagePicker fallback;

  @override
  Future<PickedReceiptImage?> pick(ReceiptImageSource source) async {
    if (!bridge.isAvailable || !bridge.supportsImagePick) {
      return fallback.pick(source);
    }
    final TossImagePickResult result = await bridge.pickImage(
      source == ReceiptImageSource.camera
          ? TossImagePickSource.camera
          : TossImagePickSource.album,
    );
    switch (result.status) {
      case TossImagePickStatus.picked:
        return _toPickedImage(result, source);
      case TossImagePickStatus.cancelled:
        return null;
      case TossImagePickStatus.unsupported:
        return fallback.pick(source);
      case TossImagePickStatus.cameraDenied:
        throw const ReceiptImagePickException(
          '카메라 권한이 없어요. 설정에서 카메라 접근을 허용해 주세요',
        );
      case TossImagePickStatus.photosDenied:
        throw const ReceiptImagePickException(
          '사진 보관함 권한이 없어요. 설정에서 사진 접근을 허용해 주세요',
        );
      case TossImagePickStatus.failed:
        throw const ReceiptImagePickException('사진을 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요');
    }
  }

  /// 받은 바이트를 [PickedReceiptImage]로 바꾼다. 형식은 바이트 앞머리를 먼저 믿는다.
  PickedReceiptImage? _toPickedImage(
    TossImagePickResult result,
    ReceiptImageSource source,
  ) {
    final Uint8List? bytes = result.bytes;
    if (bytes == null || bytes.isEmpty) {
      return null;
    }
    final String? mimeType =
        sniffImageMimeType(bytes) ?? normalizeImageMimeType(result.mimeType);
    if (mimeType == null) {
      throw const ReceiptImagePickException(
        '이 사진 형식은 읽을 수 없어요. JPEG나 PNG 사진을 골라 주세요',
      );
    }
    return PickedReceiptImage(bytes: bytes, mimeType: mimeType, source: source);
  }
}
