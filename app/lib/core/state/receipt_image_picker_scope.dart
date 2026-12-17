import 'package:material_ui/material_ui.dart';

import '../scan/receipt_image_picker.dart';

/// [ReceiptImagePicker]를 화면 트리에 내려 주는 스코프.
///
/// 앱은 여기에 [PlatformReceiptImagePicker]를 넣고, 위젯 테스트는 가짜 구현을 넣어
/// 플랫폼 채널 없이 "고른 사진"을 주입한다([ScanQuotaScope]와 같은 방식).
class ReceiptImagePickerScope extends InheritedWidget {
  const ReceiptImagePickerScope({
    super.key,
    required this.picker,
    required super.child,
  });

  /// 화면이 쓸 사진 선택기.
  final ReceiptImagePicker picker;

  /// 가장 가까운 스코프의 선택기. 스코프가 없으면 기기 선택기로 물러난다.
  static ReceiptImagePicker of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<ReceiptImagePickerScope>()
            ?.picker ??
        PlatformReceiptImagePicker();
  }

  @override
  bool updateShouldNotify(ReceiptImagePickerScope oldWidget) =>
      oldWidget.picker != picker;
}
