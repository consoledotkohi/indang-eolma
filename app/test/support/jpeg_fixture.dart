import 'dart:typed_data';

/// 테스트용 JPEG 한 장 — APP0(JFIF) + (옵션) APP1 EXIF·XMP + DQT + SOF0 + DHT + SOS + 픽셀 + EOI.
///
/// 실제 카메라 파일과 같은 마커 순서를 쓴다. EXIF 안에는 위치 태그 이름을 넣어
/// 지워졌는지 바이트로 확인한다.
Uint8List buildTestJpeg({bool withExif = true, bool withXmp = true}) {
  final BytesBuilder builder = BytesBuilder();

  void segment(int marker, List<int> payload) {
    final int length = payload.length + 2;
    builder
      ..add(<int>[0xFF, marker, (length >> 8) & 0xFF, length & 0xFF])
      ..add(payload);
  }

  builder.add(<int>[0xFF, 0xD8]);

  // APP0 — JFIF. 메타데이터가 아니라 남아야 한다.
  segment(0xE0, <int>[
    0x4A, 0x46, 0x49, 0x46, 0x00, // 'JFIF\0'
    0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00,
  ]);

  if (withExif) {
    final List<int> exif = <int>[
      0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // 'Exif\0\0'
      ...'GPSLatitude=37.5;GPSLongitude=127.0;Make=Apple;Model=iPhone'
          .codeUnits,
      0x00,
    ];
    segment(0xE1, exif);
  }
  if (withXmp) {
    final List<int> xmp = <int>[
      ...'http://ns.adobe.com/xap/1.0/\u0000'.codeUnits,
      ...'<x:xmpmeta>iPhone location 37.5,127.0</x:xmpmeta>'.codeUnits,
    ];
    segment(0xE1, xmp);
  }

  // DQT (양자화 테이블) — 65바이트.
  segment(0xDB, <int>[0x00, ...List<int>.filled(64, 0x10)]);
  // SOF0 — 8비트, 16x16, 성분 1개.
  segment(0xC0, <int>[0x08, 0x00, 0x10, 0x00, 0x10, 0x01, 0x01, 0x11, 0x00]);
  // DHT — 최소 허프만 테이블.
  segment(0xC4, <int>[0x00, ...List<int>.filled(16, 0x00)]);

  // SOS + 압축 데이터 + EOI.
  segment(0xDA, <int>[0x01, 0x01, 0x00, 0x00, 0x3F, 0x00]);
  builder.add(<int>[0x12, 0x34, 0x56, 0x78, 0xFF, 0x00, 0x9A]);
  builder.add(<int>[0xFF, 0xD9]);

  return builder.toBytes();
}

/// 바이트 배열 안에 ASCII 문자열이 있는지.
bool containsAscii(Uint8List bytes, String needle) {
  final List<int> pattern = needle.codeUnits;
  for (int i = 0; i + pattern.length <= bytes.length; i++) {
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
