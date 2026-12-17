/// 영수증 사진 고르기 — 카메라 촬영 / 앨범(웹에서는 파일 선택).
///
/// 화면은 [ReceiptImagePicker] 인터페이스에만 기대고, 실제 플러그인(`image_picker`)은
/// [PlatformReceiptImagePicker]가 감싼다. 그래서 위젯 테스트는 플랫폼 채널·권한 대화상자
/// 없이 "사용자가 고른 사진"을 그대로 주입해 전송 흐름을 확인할 수 있다.
///
/// 고른 사진은 여기서 줄이기만 하고(긴 변 1600px, 품질 85) EXIF는 지우지 않는다 —
/// 위치 정보 제거는 전송 직전에 [ReceiptProxyClient]가 바이트 단위로 한다.
library;

import 'dart:typed_data';

import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:image_picker/image_picker.dart';

import 'jpeg_exif.dart' show isJpeg;

/// 사진을 가져올 곳.
enum ReceiptImageSource {
  /// 카메라로 찍기(웹에서는 카메라가 달린 기기에서 촬영 입력이 열린다).
  camera,

  /// 앨범에서 고르기(웹에서는 파일 선택기).
  gallery,
}

/// 사용자가 고른 영수증 사진 한 장.
class PickedReceiptImage {
  const PickedReceiptImage({
    required this.bytes,
    required this.mimeType,
    required this.source,
  });

  /// 사진 바이트 — EXIF·위치 정보가 아직 남아 있을 수 있다.
  final Uint8List bytes;

  /// 실제 바이트로 확인한 형식 — `image/jpeg` · `image/png` · `image/webp`.
  final String mimeType;

  /// 어디서 가져왔는지.
  final ReceiptImageSource source;
}

/// 사진을 가져오지 못했을 때 화면에 그대로 보여 줄 안내.
///
/// 권한 거부·형식 미지원처럼 사용자가 손으로 풀 수 있는 경우를 담는다.
class ReceiptImagePickException implements Exception {
  const ReceiptImagePickException(this.message);

  /// 사용자에게 보여 줄 한 줄 안내.
  final String message;

  @override
  String toString() => 'ReceiptImagePickException: $message';
}

/// 사진 선택기 — 화면은 이것만 안다.
abstract interface class ReceiptImagePicker {
  /// [source]에서 사진 한 장을 고른다.
  ///
  /// 사용자가 고르지 않고 닫으면 null. 권한·형식 문제는
  /// [ReceiptImagePickException]으로 알린다.
  Future<PickedReceiptImage?> pick(ReceiptImageSource source);
}

/// 프록시가 받아 주는 사진 형식 — 워커의 `ALLOWED_MIME`과 같다.
const Set<String> receiptImageMimeTypes = <String>{
  'image/jpeg',
  'image/png',
  'image/webp',
};

/// 바이트 앞머리로 사진 형식을 알아본다. 모르면 null.
///
/// 브라우저는 고른 파일의 형식을 그대로 알려 주지만, 캔버스로 줄이는 과정에서
/// 실제 바이트와 이름이 어긋날 수 있어(HEIC → PNG) 바이트를 먼저 믿는다.
String? sniffImageMimeType(Uint8List bytes) {
  if (isJpeg(bytes)) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  // RIFF....WEBP
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}

/// 파일이 알려 준 형식 — 프록시가 받는 형식만 통과시킨다(`image/jpg`는 jpeg로).
String? normalizeImageMimeType(String? declared) {
  if (declared == null) {
    return null;
  }
  final String value = declared.split(';').first.trim().toLowerCase();
  if (value == 'image/jpg') {
    return 'image/jpeg';
  }
  return receiptImageMimeTypes.contains(value) ? value : null;
}

/// `image_picker` 기본 구현 — 기기의 카메라·앨범에서 영수증 사진을 받는다.
class PlatformReceiptImagePicker implements ReceiptImagePicker {
  PlatformReceiptImagePicker({
    ImagePicker? picker,
    this.maxWidth = 1600,
    this.imageQuality = 85,
  }) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// 줄일 긴 변(px) — 영수증 글씨는 읽히면서 3MB 본문 상한에 넉넉히 든다.
  final int maxWidth;

  /// 다시 저장할 품질(0~100).
  final int imageQuality;

  @override
  Future<PickedReceiptImage?> pick(ReceiptImageSource source) async {
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: source == ReceiptImageSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: maxWidth.toDouble(),
        imageQuality: imageQuality,
        // 사진 원본의 촬영 정보를 iOS가 따로 물어보지 않게 한다(위치 정보 보호).
        requestFullMetadata: false,
      );
    } on PlatformException catch (error) {
      throw ReceiptImagePickException(_permissionMessage(error));
    } on MissingPluginException {
      throw const ReceiptImagePickException('이 환경에서는 사진을 고를 수 없어요');
    }
    if (file == null) {
      return null;
    }
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      return null;
    }
    final String? mimeType =
        sniffImageMimeType(bytes) ?? normalizeImageMimeType(file.mimeType);
    if (mimeType == null) {
      throw const ReceiptImagePickException(
        '이 사진 형식은 읽을 수 없어요. JPEG나 PNG 사진을 골라 주세요',
      );
    }
    return PickedReceiptImage(bytes: bytes, mimeType: mimeType, source: source);
  }

  /// 권한·플러그인 오류를 사용자가 풀 수 있는 한 줄로 바꾼다.
  ///
  /// iOS·Android 플러그인 모두 권한 거부를 `…_access_denied` 코드로 알린다.
  String _permissionMessage(PlatformException error) {
    final String code = error.code.toLowerCase();
    if (code.contains('camera_access_denied')) {
      return '카메라 권한이 없어요. 설정에서 카메라 접근을 허용해 주세요';
    }
    if (code.contains('photo_access_denied')) {
      return '사진 보관함 권한이 없어요. 설정에서 사진 접근을 허용해 주세요';
    }
    return '사진을 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요';
  }
}
