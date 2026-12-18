import 'dart:typed_data';

import 'package:indang_eolma/core/toss/toss_bridge.dart';

/// 토스 JS 브리지 가짜 구현 — SDK·WebView 없이 배너·공유·클립보드 흐름을 확인한다.
class FakeTossBridge implements TossBridge {
  FakeTossBridge({
    this.isAvailable = true,
    this.autoRender = true,
    this.shareResult = TossShareResult.shared,
    this.copyResult = true,
    this.readResult = '',
    this.imageSaveResult = TossImageSaveResult.saved,
    this.supportsImagePick = false,
    TossImagePickResult? pickResult,
  }) : pickResult =
           pickResult ??
           const TossImagePickResult(status: TossImagePickStatus.cancelled);

  /// `window.IndangTossBridge`가 올라와 있는지.
  @override
  bool isAvailable;

  /// attach 때 바로 `onRendered`를 부를지. false면 테스트가 [emitHidden] 등으로 결과를 낸다.
  bool autoRender;

  /// `shareMessage`가 돌려줄 결과.
  TossShareResult shareResult;

  /// `copyText`가 돌려줄 성공 여부.
  bool copyResult;

  /// `readText`가 돌려줄 글(없으면 null).
  String? readResult;

  /// `saveImage`가 돌려줄 결과.
  TossImageSaveResult imageSaveResult;

  /// 토스 SDK 카메라·앨범을 쓸 수 있는지.
  @override
  bool supportsImagePick;

  /// `pickImage`가 돌려줄 결과.
  TossImagePickResult pickResult;

  /// `pickImage`로 받은 사진 소스 목록.
  final List<TossImagePickSource> pickCalls = <TossImagePickSource>[];

  /// `attachBanner` 호출 횟수 — 일반 빌드에서는 0이어야 한다.
  int attachCount = 0;

  /// 마지막으로 넘어온 광고 그룹 ID·아래 안전영역.
  String? lastAdGroupId;
  double? lastBottomInset;

  /// `detachBanner` 호출 횟수.
  int detachCount = 0;

  /// `updateBannerInset`으로 받은 값들.
  final List<double> updatedInsets = <double>[];

  /// 공유 시트로 넘어간 글들.
  final List<String> sharedMessages = <String>[];

  /// 클립보드 SDK로 복사한 글들.
  final List<String> copiedTexts = <String>[];

  /// 저장 요청으로 받은 파일 이름들.
  final List<String> savedFiles = <String>[];

  void Function()? _onRendered;
  void Function(String reason)? _onHidden;

  /// 테스트가 광고 렌더 완료를 흉내 낼 때 부른다.
  void emitRendered() {
    _onRendered?.call();
  }

  /// 테스트가 광고 실패·재고 없음을 흉내 낼 때 부른다.
  void emitHidden([String reason = 'no-fill']) {
    _onHidden?.call(reason);
  }

  @override
  void attachBanner({
    required String adGroupId,
    required double bottomInset,
    required void Function() onRendered,
    required void Function(String reason) onHidden,
  }) {
    attachCount += 1;
    lastAdGroupId = adGroupId;
    lastBottomInset = bottomInset;
    _onRendered = onRendered;
    _onHidden = onHidden;
    if (autoRender) {
      onRendered();
    }
  }

  @override
  void updateBannerInset(double bottomInset) {
    updatedInsets.add(bottomInset);
  }

  @override
  void detachBanner() {
    detachCount += 1;
  }

  @override
  Future<TossImageSaveResult> saveImage({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    savedFiles.add(fileName);
    return imageSaveResult;
  }

  @override
  Future<TossShareResult> shareMessage(String message) async {
    sharedMessages.add(message);
    return shareResult;
  }

  @override
  Future<bool> copyText(String text) async {
    copiedTexts.add(text);
    return copyResult;
  }

  @override
  Future<String?> readText() async => readResult;

  @override
  Future<TossImagePickResult> pickImage(TossImagePickSource source) async {
    pickCalls.add(source);
    return pickResult;
  }
}
