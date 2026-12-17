import 'package:material_ui/material_ui.dart';

import 'scan_quota_controller.dart';

/// [ScanQuotaController]를 화면 트리에 내려 주는 스코프.
///
/// 남은 횟수가 바뀌면(스캔 성공·한도 초과) 이 스코프를 구독한 배지가 다시 그려진다.
class ScanQuotaScope extends InheritedNotifier<ScanQuotaController> {
  const ScanQuotaScope({
    super.key,
    required ScanQuotaController controller,
    required super.child,
  }) : super(notifier: controller);

  /// 가장 가까운 스코프의 컨트롤러. 없으면 assert로 잡는다.
  static ScanQuotaController of(BuildContext context) {
    final ScanQuotaController? controller = maybeOf(context);
    assert(controller != null, 'ScanQuotaScope가 위젯 트리에 없습니다.');
    return controller!;
  }

  /// 스코프가 없으면 null(단독으로 띄우는 테스트·미리보기용).
  static ScanQuotaController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ScanQuotaScope>()
        ?.notifier;
  }
}
