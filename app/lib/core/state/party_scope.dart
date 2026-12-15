import 'package:material_ui/material_ui.dart';

import 'party_controller.dart';

/// [PartyController]를 화면 트리에 내려 주는 스코프.
///
/// 컨트롤러가 바뀌면(모임 생성·수정·참여자 토글) 이 스코프를 구독한 화면이
/// 자동으로 다시 그려진다.
class PartyScope extends InheritedNotifier<PartyController> {
  const PartyScope({
    super.key,
    required PartyController controller,
    required super.child,
  }) : super(notifier: controller);

  /// 가장 가까운 스코프의 컨트롤러. 없으면 assert로 잡는다.
  static PartyController of(BuildContext context) {
    final PartyController? controller = maybeOf(context);
    assert(controller != null, 'PartyScope가 위젯 트리에 없습니다.');
    return controller!;
  }

  /// 스코프가 없으면 null(테스트·미리보기용).
  static PartyController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<PartyScope>()?.notifier;
  }
}
