/// JPEG 메타데이터(EXIF·GPS·XMP) 제거 — 순수 Dart.
///
/// 영수증 사진을 프록시로 보내기 전에 기기·위치 정보를 지운다(기획서 v1.1
/// 「개인정보 · EXIF 제거」). 서버도 로그를 남기지 않지만, 위치가 찍힌 원본이
/// 네트워크로 나가는 일 자체를 막는 것이 앱의 책임이다.
///
/// 구현은 JPEG 세그먼트를 순서대로 훑어 APP1(EXIF·XMP)만 떼고 나머지
/// (APP0 JFIF, DQT, SOF, DHT, SOS …)는 바이트 그대로 옮긴다. 다시 인코딩하지
/// 않으므로 화질이 떨어지지 않고, 픽셀 데이터는 손대지 않는다.
library;

import 'dart:typed_data';

/// JPEG 시작 마커(SOI).
const int _soi = 0xD8;

/// JPEG 끝 마커(EOI).
const int _eoi = 0xD9;

/// 압축 이미지 데이터 시작(Scan) 마커.
const int _sos = 0xDA;

/// APP1 세그먼트 마커 — EXIF와 XMP가 여기 들어간다.
const int _app1 = 0xE1;

/// 세그먼트가 아닌 단독 마커(TEM, RSTn).
const Set<int> _standalone = <int>{
  0x01,
  0xD0,
  0xD1,
  0xD2,
  0xD3,
  0xD4,
  0xD5,
  0xD6,
  0xD7,
};

/// EXIF 헤더 `Exif\0\0`.
const List<int> _exifHeader = <int>[0x45, 0x78, 0x69, 0x66, 0x00, 0x00];

/// XMP 헤더 `http://ns.adobe.com/xap/1.0/\0`.
const List<int> _xmpHeader = <int>[
  0x68,
  0x74,
  0x74,
  0x70,
  0x3A,
  0x2F,
  0x2F,
  0x6E,
  0x73,
  0x2E,
  0x61,
  0x64,
  0x6F,
  0x62,
  0x65,
  0x2E,
  0x63,
  0x6F,
  0x6D,
  0x2F,
  0x78,
  0x61,
  0x70,
  0x2F,
  0x31,
  0x2E,
  0x30,
  0x2F,
  0x00,
];

/// JPEG인지 — 앞 두 바이트가 `FF D8`인지 본다.
bool isJpeg(Uint8List bytes) =>
    bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == _soi;

/// APP1(EXIF·XMP) 세그먼트가 하나라도 있는지. 화면의 `EXIF 제거` 배지 판단에 쓴다.
bool jpegHasExif(Uint8List bytes) {
  if (!isJpeg(bytes)) {
    return false;
  }
  int offset = 2;
  while (offset + 3 < bytes.length) {
    if (bytes[offset] != 0xFF) {
      return false;
    }
    final int marker = bytes[offset + 1];
    if (marker == _sos || marker == _eoi) {
      return false;
    }
    if (_standalone.contains(marker)) {
      offset += 2;
      continue;
    }
    final int length = (bytes[offset + 2] << 8) | bytes[offset + 3];
    if (length < 2) {
      return false;
    }
    if (marker == _app1 &&
        _isMetadataPayload(bytes, offset + 4, offset + 2 + length)) {
      return true;
    }
    offset += 2 + length;
  }
  return false;
}

/// JPEG에서 EXIF·GPS·XMP 메타데이터를 뗀 새 바이트를 돌려준다.
///
/// - JPEG가 아니면 들어온 바이트를 그대로 돌려준다(호출한 쪽이 형식을 확인한다).
/// - 세그먼트 길이가 깨진 파일은 그 지점부터를 그대로 붙여 돌려준다 — 사진을
///   잃는 것보다 메타데이터를 못 지우는 편이 낫지는 않지만, 여기서 예외를 던져
///   스캔 전체를 막지 않는다. 호출한 쪽은 [jpegHasExif]로 결과를 확인할 수 있다.
Uint8List stripJpegExif(Uint8List bytes) {
  if (!isJpeg(bytes)) {
    return bytes;
  }

  final BytesBuilder out = BytesBuilder(copy: false)..add(<int>[0xFF, _soi]);
  int offset = 2;

  while (offset + 1 < bytes.length) {
    if (bytes[offset] != 0xFF) {
      // 마커가 아니면 남은 바이트는 해석하지 않고 그대로 둔다.
      out.add(Uint8List.sublistView(bytes, offset));
      return out.toBytes();
    }

    int markerOffset = offset;
    int marker = bytes[markerOffset + 1];
    // 0xFF 채움 바이트는 마커 앞에 여러 개 올 수 있다.
    while (marker == 0xFF && markerOffset + 2 < bytes.length) {
      markerOffset += 1;
      marker = bytes[markerOffset + 1];
    }

    if (marker == _eoi) {
      out.add(Uint8List.sublistView(bytes, markerOffset));
      return out.toBytes();
    }
    if (marker == _sos) {
      // 압축 데이터부터는 마커 구조가 아니므로 통째로 옮기고 끝낸다.
      out.add(Uint8List.sublistView(bytes, markerOffset));
      return out.toBytes();
    }
    if (_standalone.contains(marker)) {
      out.add(Uint8List.sublistView(bytes, markerOffset, markerOffset + 2));
      offset = markerOffset + 2;
      continue;
    }
    if (markerOffset + 3 >= bytes.length) {
      out.add(Uint8List.sublistView(bytes, markerOffset));
      return out.toBytes();
    }

    final int length = (bytes[markerOffset + 2] << 8) | bytes[markerOffset + 3];
    if (length < 2 || markerOffset + 2 + length > bytes.length) {
      // 길이가 깨졌다 — 더 읽을 수 없으니 남은 바이트를 그대로 둔다.
      out.add(Uint8List.sublistView(bytes, markerOffset));
      return out.toBytes();
    }

    final int payloadStart = markerOffset + 4;
    final int segmentEnd = markerOffset + 2 + length;
    final bool drop =
        marker == _app1 && _isMetadataPayload(bytes, payloadStart, segmentEnd);
    if (!drop) {
      out.add(Uint8List.sublistView(bytes, markerOffset, segmentEnd));
    }
    offset = segmentEnd;
  }

  return out.toBytes();
}

/// APP1 안에 EXIF 또는 XMP 헤더가 있는지.
bool _isMetadataPayload(Uint8List bytes, int start, int end) {
  return _startsWith(bytes, start, end, _exifHeader) ||
      _startsWith(bytes, start, end, _xmpHeader) ||
      _containsAscii(bytes, start, end, 'Exif');
}

/// [start]부터 [header]가 그대로 있는지.
bool _startsWith(Uint8List bytes, int start, int end, List<int> header) {
  if (end - start < header.length) {
    return false;
  }
  for (int i = 0; i < header.length; i++) {
    if (bytes[start + i] != header[i]) {
      return false;
    }
  }
  return true;
}

/// 세그먼트 안에 ASCII 문자열이 있는지 — 헤더가 조금 밀려 있어도 EXIF를 놓치지 않게.
bool _containsAscii(Uint8List bytes, int start, int end, String needle) {
  final List<int> pattern = <int>[
    for (final int code in needle.codeUnits) code,
  ];
  final int limit = end - pattern.length;
  for (int i = start; i <= limit; i++) {
    bool matched = true;
    for (int j = 0; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) {
        matched = false;
        break;
      }
    }
    if (matched) {
      return true;
    }
  }
  return false;
}
