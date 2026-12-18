import 'package:material_ui/material_ui.dart';

import 'settlement_sharer.dart';

/// 앱이 쓸 정산 공유 구현을 화면 트리에 내려 주는 스코프.
///
/// 앱은 카카오 SDK 구현([KakaoSettlementSharer])을 넣고, 위젯 테스트는 결과만 돌려주는
/// 가짜를 넣어 실제 SDK·네트워크 없이 "무엇을 보냈고 무엇이 보였는지"를 확인한다.
class SettlementShareScope extends InheritedWidget {
  const SettlementShareScope({
    super.key,
    required this.sharer,
    required super.child,
  });

  /// 공유 미리보기가 쓸 구현.
  final SettlementSharer sharer;

  /// 가장 가까운 스코프의 구현. 스코프가 없으면 카카오 SDK 구현을 쓴다.
  static SettlementSharer of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<SettlementShareScope>()
            ?.sharer ??
        const KakaoSettlementSharer();
  }

  @override
  bool updateShouldNotify(SettlementShareScope oldWidget) =>
      oldWidget.sharer != sharer;
}
