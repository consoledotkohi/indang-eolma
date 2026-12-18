import 'dart:typed_data';

import 'toss_bridge.dart';

/// 웹이 아닌 빌드(VM 테스트·모바일 앱)의 브리지 — 아무 일도 하지 않고 "미지원"을 돌려준다.
TossBridge createBridge() => const _StubTossBridge();

class _StubTossBridge implements TossBridge {
  const _StubTossBridge();

  @override
  bool get isAvailable => false;

  @override
  void attachBanner({
    required String adGroupId,
    required double bottomInset,
    required void Function() onRendered,
    required void Function(String reason) onHidden,
  }) {
    onHidden('unsupported');
  }

  @override
  void updateBannerInset(double bottomInset) {}

  @override
  void detachBanner() {}

  @override
  Future<TossImageSaveResult> saveImage({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    return TossImageSaveResult.unsupported;
  }

  @override
  Future<TossShareResult> shareMessage(String message) async {
    return TossShareResult.unsupported;
  }

  @override
  Future<bool> copyText(String text) async => false;

  @override
  Future<String?> readText() async => null;

  @override
  bool get supportsImagePick => false;

  @override
  Future<TossImagePickResult> pickImage(TossImagePickSource source) async {
    return const TossImagePickResult(status: TossImagePickStatus.unsupported);
  }
}
