import '../toss/toss_bridge.dart';
import 'settlement_share_content.dart';
import 'settlement_sharer.dart';

/// 토스 미니앱의 정산 공유 — 카카오톡 공유 SDK 대신 토스 네이티브 공유 시트를 연다.
///
/// 앱인토스 WebView에서는 카카오톡 공유 SDK가 동작하지 않고(딥링크만 제공) 카톡 외 다른
/// 앱으로도 보내려면 토스 SDK `Share.sendMessage`를 써야 한다. 공유 글은 카톡 카드와 같은
/// 내용을 글 그대로 옮긴 [SettlementShareContent.toPlainText]다.
///
/// 브리지를 못 쓰면(일반 브라우저 미리보기 등) [ShareOutcome.unsupported]로 돌려 화면이
/// 기존 fallback 시트(문구 복사·이미지 저장)를 띄우게 한다.
class TossSettlementSharer implements SettlementSharer {
  const TossSettlementSharer({this.bridge});

  final TossBridge? bridge;

  @override
  Future<ShareOutcome> share(SettlementShareContent content) async {
    final TossBridge target = bridge ?? createTossBridge();
    try {
      final TossShareResult result = await target.shareMessage(
        content.toPlainText(),
      );
      return switch (result) {
        TossShareResult.shared => ShareOutcome.shared,
        TossShareResult.unsupported => ShareOutcome.unsupported,
        TossShareResult.failed => ShareOutcome.failed,
      };
    } on Object {
      return ShareOutcome.failed;
    }
  }
}
