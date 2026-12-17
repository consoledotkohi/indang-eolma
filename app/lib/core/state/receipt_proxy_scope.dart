import 'package:material_ui/material_ui.dart';

import '../scan/receipt_proxy_client.dart';

/// 앱이 쓸 영수증 프록시 클라이언트를 화면 트리에 내려 주는 스코프.
///
/// 앱은 빌드할 때 넣은 `RECEIPT_PROXY_URL`로 만든 클라이언트를 넣고, 위젯 테스트는
/// 가짜 전송([ReceiptTransport])을 물린 클라이언트를 넣어 실제 네트워크 없이
/// "무엇이 전송됐는지"를 확인한다.
class ReceiptProxyScope extends InheritedWidget {
  const ReceiptProxyScope({
    super.key,
    required this.client,
    required super.child,
  });

  /// 스캔 화면이 쓸 클라이언트.
  final ReceiptProxyClient client;

  /// 가장 가까운 스코프의 클라이언트. 스코프가 없으면 환경 설정을 읽는다.
  static ReceiptProxyClient of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<ReceiptProxyScope>()
            ?.client ??
        ReceiptProxyClient.fromEnvironment();
  }

  @override
  bool updateShouldNotify(ReceiptProxyScope oldWidget) =>
      oldWidget.client != client;
}
