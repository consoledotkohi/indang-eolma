import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// [RepaintBoundary] 하나를 고해상도 PNG 바이트로 굽는다.
///
/// `image_gallery_saver`·`share_plus` 같은 네이티브 플러그인을 붙이지 않고, 화면에
/// 그려진 영수증을 순수 Flutter로 이미지화한다. 그래서 위젯 테스트에서도 바이트가
/// 0보다 큰지 그대로 검증할 수 있고, 플랫폼별 권한도 늘지 않는다.
///
/// [pixelRatio]는 3을 쓴다(아이폰 3배 화면과 같은 해상도). 큰 값은 메모리를 많이 쓴다.
Future<Uint8List> captureBoundaryPng(
  GlobalKey key, {
  double pixelRatio = 3,
}) async {
  final BuildContext? context = key.currentContext;
  final RenderObject? object = context?.findRenderObject();
  if (object is! RenderRepaintBoundary) {
    throw StateError('영수증 영역(RepaintBoundary)을 찾을 수 없습니다.');
  }
  final ui.Image image = await object.toImage(pixelRatio: pixelRatio);
  try {
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (data == null) {
      throw StateError('PNG 인코딩에 실패했습니다.');
    }
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
