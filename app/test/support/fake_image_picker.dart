import 'dart:typed_data';

import 'package:indang_eolma/core/scan/receipt_image_picker.dart';

/// 사진 선택기 가짜 구현 — 플랫폼 채널·권한 대화상자 없이 "고른 사진"을 돌려준다.
///
/// 화면이 실제로 어떤 소스로 사진을 부탁했는지([calls])와, 사진을 고르지 않고
/// 닫은 경우([image]가 null), 권한 거부 같은 실패([error])를 그대로 재현한다.
class FakeReceiptImagePicker implements ReceiptImagePicker {
  FakeReceiptImagePicker({this.image, this.error});

  /// `pick`이 돌려줄 사진. null이면 사용자가 취소한 것으로 본다.
  PickedReceiptImage? image;

  /// 던질 예외(권한 거부·형식 미지원 등).
  Object? error;

  /// 불린 순서대로 소스.
  final List<ReceiptImageSource> calls = <ReceiptImageSource>[];

  @override
  Future<PickedReceiptImage?> pick(ReceiptImageSource source) async {
    calls.add(source);
    final Object? failure = error;
    if (failure != null) {
      throw failure;
    }
    return image;
  }
}

/// [bytes]를 그대로 담은 "고른 사진" — 형식은 바이트가 아니라 인자로 정한다.
PickedReceiptImage pickedImage(
  Uint8List bytes, {
  String mimeType = 'image/jpeg',
  ReceiptImageSource source = ReceiptImageSource.gallery,
}) {
  return PickedReceiptImage(bytes: bytes, mimeType: mimeType, source: source);
}

/// 작은 PNG 한 장 — 앞머리 서명만 실제와 같다(형식 전달 확인용).
Uint8List buildTestPng() {
  return Uint8List.fromList(<int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x10,
    0x00,
    0x00,
    0x00,
    0x10,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0xF3,
    0xFF,
    0x61,
  ]);
}
