import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'toss_bridge.dart';

/// 웹 빌드의 토스 브리지 — `toss_bridge.js`가 노출한 `window.IndangTossBridge`를 부른다.
TossBridge createBridge() => TossBridgeWeb();

@JS('IndangTossBridge')
external _IndangTossBridge? get _bridge;

/// `toss/src/bridge.ts`의 `window.IndangTossBridge` 모양.
extension type _IndangTossBridge(JSObject _) implements JSObject {
  external void attachBanner(JSObject params);
  external void updateBannerInset(JSNumber bottomInset);
  external void detachBanner();
  external JSPromise<JSString> saveImage(
    JSString base64,
    JSString fileName,
    JSString mimeType,
  );
  external JSPromise<JSString> shareMessage(JSString message);
  external JSPromise<JSBoolean> copyText(JSString text);
  external JSPromise<JSString?> readText();
  external JSBoolean supportsImagePick();
  external JSPromise<_PickImageResult> pickImage(JSString source);
}

/// `pickImage`가 돌려주는 JS 객체 `{ status, base64?, mimeType? }`.
extension type _PickImageResult(JSObject _) implements JSObject {
  external JSString get status;
  external JSString? get base64;
  external JSString? get mimeType;
}

/// `toss_bridge.js`의 전역 함수를 Dart에서 부르는 구현.
class TossBridgeWeb implements TossBridge {
  /// JS 쪽 `onStateChange(state, reason)` 콜백 — GC되지 않게 인스턴스가 붙잡아 둔다.
  JSObject? _stateCallback;

  /// 지금 부착 요청의 콜백 — 늦게 온 이전 요청의 콜백을 무시하려고 세대를 센다.
  int _generation = 0;

  @override
  bool get isAvailable => _bridge != null;

  @override
  void attachBanner({
    required String adGroupId,
    required double bottomInset,
    required void Function() onRendered,
    required void Function(String reason) onHidden,
  }) {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      onHidden('bridge-missing');
      return;
    }
    final int generation = ++_generation;
    final JSExportedDartFunction callback = ((JSString state, JSString reason) {
      if (generation != _generation) {
        return;
      }
      if (state.toDart == 'rendered') {
        onRendered();
      } else {
        onHidden(reason.toDart);
      }
    }).toJS;
    _stateCallback = callback;

    final JSObject params = JSObject();
    params['adGroupId'] = adGroupId.toJS;
    params['bottomInset'] = bottomInset.toJS;
    params['onStateChange'] = _stateCallback!;
    try {
      bridge.attachBanner(params);
    } catch (_) {
      onHidden('bridge-error');
    }
  }

  @override
  void updateBannerInset(double bottomInset) {
    try {
      _bridge?.updateBannerInset(bottomInset.toJS);
    } catch (_) {
      // 여백 갱신 실패는 광고 동작을 막지 않는다.
    }
  }

  @override
  void detachBanner() {
    _generation += 1;
    _stateCallback = null;
    try {
      _bridge?.detachBanner();
    } catch (_) {
      // 이미 사라진 브리지 정리는 무시한다.
    }
  }

  @override
  Future<TossImageSaveResult> saveImage({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      return TossImageSaveResult.unsupported;
    }
    final JSString result = await bridge
        .saveImage(base64Encode(bytes).toJS, fileName.toJS, mimeType.toJS)
        .toDart;
    return result.toDart == 'saved'
        ? TossImageSaveResult.saved
        : TossImageSaveResult.unsupported;
  }

  @override
  Future<TossShareResult> shareMessage(String message) async {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      return TossShareResult.unsupported;
    }
    try {
      final JSString result = await bridge.shareMessage(message.toJS).toDart;
      return switch (result.toDart) {
        'shared' => TossShareResult.shared,
        'failed' => TossShareResult.failed,
        _ => TossShareResult.unsupported,
      };
    } on Object {
      return TossShareResult.failed;
    }
  }

  @override
  Future<bool> copyText(String text) async {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      return false;
    }
    try {
      final JSBoolean result = await bridge.copyText(text.toJS).toDart;
      return result.toDart;
    } on Object {
      return false;
    }
  }

  @override
  Future<String?> readText() async {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      return null;
    }
    try {
      final JSString? result = await bridge.readText().toDart;
      return result?.toDart;
    } on Object {
      return null;
    }
  }

  @override
  bool get supportsImagePick {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      return false;
    }
    try {
      return bridge.supportsImagePick().toDart;
    } on Object {
      return false;
    }
  }

  @override
  Future<TossImagePickResult> pickImage(TossImagePickSource source) async {
    final _IndangTossBridge? bridge = _bridge;
    if (bridge == null) {
      return const TossImagePickResult(status: TossImagePickStatus.unsupported);
    }
    try {
      final _PickImageResult result = await bridge
          .pickImage(
            source == TossImagePickSource.camera ? 'camera'.toJS : 'album'.toJS,
          )
          .toDart;
      final String status = result.status.toDart;
      if (status == 'picked') {
        final String? rawBase64 = result.base64?.toDart;
        if (rawBase64 == null || rawBase64.isEmpty) {
          return const TossImagePickResult(status: TossImagePickStatus.failed);
        }
        // 줄바꿈·공백이 섞여 와도 디코딩이 깨지지 않게 걷어 낸다.
        final String cleaned = rawBase64.replaceAll(RegExp(r'\s+'), '');
        if (cleaned.isEmpty) {
          return const TossImagePickResult(status: TossImagePickStatus.failed);
        }
        return TossImagePickResult(
          status: TossImagePickStatus.picked,
          bytes: base64Decode(cleaned),
          mimeType: result.mimeType?.toDart,
        );
      }
      return TossImagePickResult(status: _pickStatusFromJs(status));
    } on Object {
      return const TossImagePickResult(status: TossImagePickStatus.failed);
    }
  }

  TossImagePickStatus _pickStatusFromJs(String status) {
    return switch (status) {
      'cancelled' => TossImagePickStatus.cancelled,
      'unsupported' => TossImagePickStatus.unsupported,
      'camera-denied' => TossImagePickStatus.cameraDenied,
      'photos-denied' => TossImagePickStatus.photosDenied,
      _ => TossImagePickStatus.failed,
    };
  }
}
