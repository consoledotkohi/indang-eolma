import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/scan/jpeg_exif.dart';

import 'support/jpeg_fixture.dart';

void main() {
  group('JPEG EXIF 제거', () {
    test('EXIF·GPS·XMP 세그먼트를 떼고 JFIF·화상 데이터는 그대로 둔다', () {
      final Uint8List original = buildTestJpeg();
      expect(jpegHasExif(original), isTrue);
      expect(containsAscii(original, 'GPSLatitude'), isTrue);

      final Uint8List stripped = stripJpegExif(original);

      expect(stripped.length, lessThan(original.length));
      expect(stripped.sublist(0, 2), <int>[0xFF, 0xD8]);
      expect(stripped.sublist(stripped.length - 2), <int>[0xFF, 0xD9]);
      expect(containsAscii(stripped, 'Exif'), isFalse);
      expect(containsAscii(stripped, 'GPSLatitude'), isFalse);
      expect(containsAscii(stripped, 'xmpmeta'), isFalse);
      expect(containsAscii(stripped, 'iPhone'), isFalse);
      expect(jpegHasExif(stripped), isFalse);

      // 색 프로파일(JFIF)과 압축 데이터는 남는다.
      expect(containsAscii(stripped, 'JFIF'), isTrue);
      expect(containsAscii(stripped, 'Apple'), isFalse);
      expect(
        containsAscii(stripped, String.fromCharCodes(<int>[0x12, 0x34, 0x56])),
        isTrue,
      );
      // DQT·SOF0·SOS 마커가 그대로 있는지 — 마커 두 바이트로 확인한다.
      for (final int marker in <int>[0xDB, 0xC0, 0xDA]) {
        expect(
          _hasMarker(stripped, marker),
          isTrue,
          reason: 'FF${marker.toRadixString(16)} 마커가 사라졌다',
        );
      }
    });

    test('EXIF가 없는 JPEG는 바이트가 그대로다', () {
      final Uint8List plain = buildTestJpeg(withExif: false, withXmp: false);
      expect(jpegHasExif(plain), isFalse);
      final Uint8List stripped = stripJpegExif(plain);
      expect(stripped, plain);
    });

    test('두 번 지워도 결과가 같다(멱등)', () {
      final Uint8List once = stripJpegExif(buildTestJpeg());
      final Uint8List twice = stripJpegExif(once);
      expect(twice, once);
    });

    test('JPEG가 아니면 받은 그대로 돌려준다', () {
      final Uint8List png = Uint8List.fromList(<int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        1,
        2,
      ]);
      expect(isJpeg(png), isFalse);
      expect(stripJpegExif(png), png);
      expect(jpegHasExif(png), isFalse);
    });

    test('세그먼트 길이가 깨진 파일도 예외 없이 돌려준다', () {
      final Uint8List broken = Uint8List.fromList(<int>[
        0xFF, 0xD8, // SOI
        0xFF, 0xE1, 0x7F, 0xFF, 0x45, 0x78, 0x69, 0x66, // 길이가 파일보다 크다
      ]);
      final Uint8List stripped = stripJpegExif(broken);
      expect(stripped, isNotEmpty);
      expect(stripped.sublist(0, 2), <int>[0xFF, 0xD8]);
    });
  });
}

/// 바이트 안에 `FF <marker>`가 있는지.
bool _hasMarker(Uint8List bytes, int marker) {
  for (int i = 0; i + 1 < bytes.length; i++) {
    if (bytes[i] == 0xFF && bytes[i + 1] == marker) {
      return true;
    }
  }
  return false;
}
