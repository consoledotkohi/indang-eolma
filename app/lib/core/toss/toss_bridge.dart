/// 토스 미니앱(앱인토스) JS 브리지 계약.
///
/// Flutter 웹 빌드는 npm 모듈(`@apps-in-toss/web-framework`)을 직접 부를 수 없어
/// `toss/src/bridge.ts`를 번들한 `window.IndangTossBridge`를 통한다. 이 파일은 그 전역
/// 객체를 감싸는 [TossBridge] 인터페이스만 두고, 실제 구현은 웹 전용
/// `toss_bridge_web.dart`(dart:js_interop), 그 밖의 빌드·테스트는 아무것도 하지 않는
/// `toss_bridge_stub.dart`가 맡는다(조건부 import).
///
/// 화면·서비스(`TossBannerController`, `TossSettlementSharer`, 클립보드/이미지 저장)는
/// 이 계약에만 기대므로, 테스트에서는 가짜 구현을 꽂아 SDK 없이 흐름을 확인한다.
library;

import 'dart:typed_data';

import 'toss_bridge_stub.dart'
    if (dart.library.js_interop) 'toss_bridge_web.dart'
    as impl;

/// 정산 영수증 PNG 저장 결과.
enum TossImageSaveResult {
  /// 토스 SDK(`File.saveBase64`)로 기기에 저장했다.
  saved,

  /// 토스 SDK를 쓸 수 없어(일반 브라우저 미리보기 등) 호출자가 다른 길을 찾아야 한다.
  unsupported,
}

/// 토스 공유 시트(`Share.sendMessage`) 결과.
enum TossShareResult {
  /// 공유 시트를 열었다.
  shared,

  /// 토스 환경이 아니거나 토스 앱 버전이 낮아 쓸 수 없다.
  unsupported,

  /// 열려다 실패했다.
  failed,
}

/// 앱인토스 WebView 브리지 — 배너 광고 · 이미지 저장 · 공유 · 클립보드.
abstract interface class TossBridge {
  /// 이 빌드에 `toss_bridge.js`(`window.IndangTossBridge`)가 올라와 있는지.
  bool get isAvailable;

  /// 배너 광고를 붙인다.
  ///
  /// 광고가 그려지면 [onRendered], 미지원·초기화 실패·재고 없음·렌더 실패면
  /// [onHidden]을 부른다(이유 문자열은 로그·테스트용). SDK 호출은 전부 비동기 콜백이라
  /// 이 함수는 붙이기를 시작하기만 하고 바로 돌아온다.
  void attachBanner({
    required String adGroupId,
    required double bottomInset,
    required void Function() onRendered,
    required void Function(String reason) onHidden,
  });

  /// Flutter가 비워 둔 아래쪽 안전영역(px)이 바뀌면 배너 컨테이너 여백을 맞춘다.
  void updateBannerInset(double bottomInset);

  /// 붙인 배너와 DOM 컨테이너를 제거한다.
  void detachBanner();

  /// PNG 바이트를 토스 SDK(`File.saveBase64`)로 기기에 저장한다.
  Future<TossImageSaveResult> saveImage({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  });

  /// 토스 네이티브 공유 시트(`Share.sendMessage`)로 글을 보낸다.
  Future<TossShareResult> shareMessage(String message);

  /// 토스 SDK(`Clipboard.setText`)로 글을 복사한다. 성공 여부를 돌려준다.
  Future<bool> copyText(String text);

  /// 토스 SDK(`Clipboard.getText`)로 글을 읽는다. 못 읽으면 null.
  Future<String?> readText();
}

/// 플랫폼에 맞는 브리지를 만든다 — 웹은 JS 브리지, 그 밖은 스텁.
TossBridge createTossBridge() => impl.createBridge();
