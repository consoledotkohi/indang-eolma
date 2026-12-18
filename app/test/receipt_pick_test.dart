import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart'
    show CameraDevice, ImagePicker, ImageSource, XFile;
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/scan/receipt_image_picker.dart';
import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';
import 'package:indang_eolma/core/scan/scan_quota.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/storage/app_prefs.dart';
import 'package:indang_eolma/core/toss/toss_bridge.dart';
import 'package:indang_eolma/core/toss/toss_receipt_image_picker.dart';
import 'package:indang_eolma/platform/app_platform.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_image_picker.dart';
import 'support/fake_toss_bridge.dart';
import 'support/fake_transport.dart';
import 'support/jpeg_fixture.dart';
import 'support/pump_app.dart';

const String _chingdao = 'sample-chingdao';

/// 테스트용 프록시 클라이언트 — 실제 네트워크 없이 보낸 요청을 들여다본다.
ReceiptProxyClient _configuredClient(FakeTransport transport) {
  return ReceiptProxyClient(
    baseUrl: 'https://proxy.example.workers.dev',
    transport: transport,
  );
}

/// 홈 퀵바 `영수증 스캔`을 눌러 사진 소스 시트를 연다.
Future<void> _openSourceSheet(WidgetTester tester) async {
  await tester.tap(find.text('영수증 스캔'));
  await tester.pumpAndSettle();
}

/// 사진 선택기 — 고른 사진과 권한 거부를 그대로 재현한다.
class _FakeImagePicker extends ImagePicker {
  _FakeImagePicker({this.file, this.error});

  XFile? file;
  Object? error;

  ImageSource? lastSource;
  double? lastMaxWidth;
  int? lastImageQuality;
  bool? lastRequestFullMetadata;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    lastSource = source;
    lastMaxWidth = maxWidth;
    lastImageQuality = imageQuality;
    lastRequestFullMetadata = requestFullMetadata;
    final Object? failure = error;
    if (failure != null) {
      throw failure;
    }
    return file;
  }
}

/// HEIC 사진 한 장 — 형식 표시만 실제와 같다(`ftypheic`).
Uint8List _buildHeic() {
  return Uint8List.fromList(<int>[
    0x00, 0x00, 0x00, 0x18, // box size
    0x66, 0x74, 0x79, 0x70, // 'ftyp'
    0x68, 0x65, 0x69, 0x63, // 'heic'
    0x00, 0x00, 0x00, 0x00,
    0x6D, 0x69, 0x66, 0x31,
    0x68, 0x65, 0x69, 0x63,
  ]);
}

void main() {
  group('Commit 12 — 사진 소스 선택과 전송', () {
    testWidgets('`영수증 스캔`을 누르면 카메라·앨범·샘플을 고르는 시트가 뜬다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);

      await _openSourceSheet(tester);

      expect(find.text('영수증 사진'), findsOneWidget);
      expect(find.text('카메라로 찍기'), findsOneWidget);
      expect(find.text('앨범에서 고르기'), findsOneWidget);
      expect(find.text('예시 영수증으로 체험하기'), findsOneWidget);
      expect(find.text('영수증 확인'), findsNothing);
    });

    testWidgets('앨범에서 고른 사진이 EXIF를 뺀 채 프록시로 전송된다', (WidgetTester tester) async {
      useTallSurface(tester);
      final Uint8List picked = buildTestJpeg();
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        image: pickedImage(picked),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      expect(picker.calls, <ReceiptImageSource>[ReceiptImageSource.gallery]);
      expect(transport.calls, 1);
      final FakeTransportCall call = transport.lastCall!;
      expect(
        call.endpoint.toString(),
        'https://proxy.example.workers.dev/scan',
      );
      expect(call.json['mimeType'], 'image/jpeg');
      expect(call.json['currencyHint'], CurrencyCodes.cny);

      // 고른 사진에서 위치·기기 정보만 떼어 보낸다.
      final Uint8List sent = call.imageBytes;
      expect(containsAscii(sent, 'GPSLatitude'), isFalse);
      expect(containsAscii(sent, 'iPhone'), isFalse);
      expect(sent.length, lessThan(picked.length));
      expect(sent.sublist(0, 2), <int>[0xFF, 0xD8]);

      // 보낸 사진으로 채운 검수 화면 + 전송 배지.
      expect(find.text('훠궈 영수증 · 3품목'), findsOneWidget);
      expect(find.text('EXIF 제거 · 암호화 전송 완료'), findsOneWidget);
      expect(find.byKey(const Key('scan-review-sample-badge')), findsNothing);
    });

    testWidgets('카메라로 찍기는 카메라 소스로 사진을 부탁한다', (WidgetTester tester) async {
      useTallSurface(tester);
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-camera')));
      await tester.pumpAndSettle();

      expect(picker.calls, <ReceiptImageSource>[ReceiptImageSource.camera]);
      expect(transport.calls, 1);
      expect(find.text('영수증 확인'), findsOneWidget);
    });

    testWidgets('사진 고르기를 취소하면 아무 일도 일어나지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker();
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      expect(picker.calls, <ReceiptImageSource>[ReceiptImageSource.gallery]);
      expect(transport.calls, 0);
      expect(find.text('영수증 확인'), findsNothing);
      expect(find.text('영수증 사진'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('소스 시트를 그냥 닫으면 검수 화면을 열지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      // 시트 바깥(위쪽 배경)을 눌러 닫는다.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(picker.calls, isEmpty);
      expect(transport.calls, 0);
      expect(find.text('영수증 확인'), findsNothing);
    });

    testWidgets('예시 영수증은 서버 전송 없이 열리고 배지도 예시다', (WidgetTester tester) async {
      useTallSurface(tester);
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(tester, receiptClient: _configuredClient(transport));

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-sample')));
      await tester.pumpAndSettle();

      expect(transport.calls, 0);
      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);
      expect(find.text('예시 영수증 · 서버 전송 없음'), findsOneWidget);
      expect(find.text('EXIF 제거 · 암호화 전송 완료'), findsNothing);
    });

    testWidgets('사진 접근이 거부되면 안내만 띄우고 검수 화면을 열지 않는다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        error: const ReceiptImagePickException(
          '카메라 권한이 없어요. 설정에서 카메라 접근을 허용해 주세요',
        ),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-camera')));
      await tester.pumpAndSettle();

      expect(find.text('카메라 권한이 없어요. 설정에서 카메라 접근을 허용해 주세요'), findsOneWidget);
      expect(transport.calls, 0);
      expect(find.text('영수증 확인'), findsNothing);
    });

    testWidgets('오늘 스캔을 다 썼으면 사진 소스 시트도 열지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      await pumpApp(
        tester,
        imagePicker: picker,
        prefs: MemoryAppPrefs(
          onboardingCompleted: true,
          scanQuota: const ScanQuota(used: 10),
        ),
      );

      await _openSourceSheet(tester);

      expect(find.text('오늘 스캔 10회를 다 썼어요 · 내일 다시 채워져요'), findsOneWidget);
      expect(find.text('영수증 사진'), findsNothing);
      expect(picker.calls, isEmpty);
    });

    testWidgets('PNG 사진은 PNG로 보내고 EXIF 문구는 달지 않는다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final Uint8List png = buildTestPng();
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        image: pickedImage(png, mimeType: 'image/png'),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      expect(transport.lastCall!.json['mimeType'], 'image/png');
      // JPEG가 아니면 EXIF를 떼는 단계가 없으므로 그 바이트를 그대로 보낸다.
      expect(transport.lastCall!.imageBytes, png);
      expect(find.text('암호화 전송 완료'), findsOneWidget);
      expect(find.text('EXIF 제거 · 암호화 전송 완료'), findsNothing);
    });

    testWidgets('고른 사진으로 채운 검수 화면에서 저장하면 모임에 지출이 붙는다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(
        tester,
        imagePicker: FakeReceiptImagePicker(
          image: pickedImage(buildTestJpeg()),
        ),
        receiptClient: _configuredClient(jsonTransport(successBody())),
      );
      final int before = controller.partyById(_chingdao)!.expenses.length;

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('scan-review-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-review-confirm-save')));
      await tester.pumpAndSettle();

      final Party party = controller.partyById(_chingdao)!;
      expect(party.expenses.length, before + 1);
      expect(party.expenses.last.title, '훠궈');
      expect(party.expenses.last.items.length, 3);
      expect(find.text('훠궈 지출을 추가했어요'), findsOneWidget);
    });

    testWidgets('원장 `지출 추가`의 영수증 스캔 탭에서도 고른 사진이 전송된다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final FakeReceiptImagePicker picker = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        imagePicker: picker,
        receiptClient: _configuredClient(transport),
      );

      await tester.tap(find.byKey(const Key('home-party-card-$_chingdao')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ledger-add-expense')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-expense-tab-scan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-expense-scan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      expect(picker.calls, <ReceiptImageSource>[ReceiptImageSource.gallery]);
      expect(transport.calls, 1);
      expect(find.text('훠궈 영수증 · 3품목'), findsOneWidget);
    });
  });

  group('Commit 12 — 사진 형식 알아보기', () {
    test('앞머리 바이트로 JPEG·PNG·WebP를 가른다', () {
      expect(sniffImageMimeType(buildTestJpeg()), 'image/jpeg');
      expect(sniffImageMimeType(buildTestPng()), 'image/png');
      expect(
        sniffImageMimeType(
          Uint8List.fromList(<int>[
            0x52,
            0x49,
            0x46,
            0x46,
            0x24,
            0x00,
            0x00,
            0x00,
            0x57,
            0x45,
            0x42,
            0x50,
            0x56,
            0x50,
            0x38,
            0x20,
          ]),
        ),
        'image/webp',
      );
      expect(sniffImageMimeType(_buildHeic()), isNull);
      expect(sniffImageMimeType(Uint8List.fromList(<int>[0x00, 0x01])), isNull);
    });

    test('파일이 알려 준 형식은 프록시가 받는 것만 통과시킨다', () {
      expect(normalizeImageMimeType('image/jpg'), 'image/jpeg');
      expect(normalizeImageMimeType('IMAGE/PNG; charset=binary'), 'image/png');
      expect(normalizeImageMimeType('image/webp'), 'image/webp');
      expect(normalizeImageMimeType('image/heic'), isNull);
      expect(normalizeImageMimeType(null), isNull);
    });
  });

  group('Commit 12 — image_picker 기본 구현', () {
    test('긴 변 1600·품질 85로 줄이고, 메타데이터는 요청하지 않는다', () async {
      final Uint8List bytes = buildTestJpeg();
      final _FakeImagePicker plugin = _FakeImagePicker(
        file: XFile.fromData(
          bytes,
          mimeType: 'image/jpeg',
          name: 'receipt.jpg',
        ),
      );
      final PlatformReceiptImagePicker picker = PlatformReceiptImagePicker(
        picker: plugin,
      );

      final PickedReceiptImage? picked = await picker.pick(
        ReceiptImageSource.gallery,
      );

      expect(plugin.lastSource, ImageSource.gallery);
      expect(plugin.lastMaxWidth, 1600);
      expect(plugin.lastImageQuality, 85);
      expect(plugin.lastRequestFullMetadata, isFalse);
      expect(picked, isNotNull);
      expect(picked!.bytes, bytes);
      expect(picked.mimeType, 'image/jpeg');
      expect(picked.source, ReceiptImageSource.gallery);
    });

    test('카메라 소스는 카메라로 부탁한다', () async {
      final _FakeImagePicker plugin = _FakeImagePicker(
        file: XFile.fromData(buildTestJpeg(), mimeType: 'image/jpeg'),
      );
      await PlatformReceiptImagePicker(picker: plugin)
          .pick(ReceiptImageSource.camera);
      expect(plugin.lastSource, ImageSource.camera);
    });

    test('사진을 고르지 않으면 null, 빈 파일도 null', () async {
      final PlatformReceiptImagePicker cancelled = PlatformReceiptImagePicker(
        picker: _FakeImagePicker(),
      );
      expect(await cancelled.pick(ReceiptImageSource.gallery), isNull);

      final PlatformReceiptImagePicker empty = PlatformReceiptImagePicker(
        picker: _FakeImagePicker(
          file: XFile.fromData(Uint8List(0), mimeType: 'image/jpeg'),
        ),
      );
      expect(await empty.pick(ReceiptImageSource.gallery), isNull);
    });

    test('권한이 거부되면 사용자가 풀 수 있는 안내로 바꾼다', () async {
      final PlatformReceiptImagePicker cameraDenied =
          PlatformReceiptImagePicker(
            picker: _FakeImagePicker(
              error: PlatformException(code: 'camera_access_denied'),
            ),
          );
      await expectLater(
        cameraDenied.pick(ReceiptImageSource.camera),
        throwsA(
          isA<ReceiptImagePickException>().having(
            (ReceiptImagePickException e) => e.message,
            'message',
            '카메라 권한이 없어요. 설정에서 카메라 접근을 허용해 주세요',
          ),
        ),
      );

      final PlatformReceiptImagePicker photoDenied = PlatformReceiptImagePicker(
        picker: _FakeImagePicker(
          error: PlatformException(code: 'photo_access_denied'),
        ),
      );
      await expectLater(
        photoDenied.pick(ReceiptImageSource.gallery),
        throwsA(
          isA<ReceiptImagePickException>().having(
            (ReceiptImagePickException e) => e.message,
            'message',
            '사진 보관함 권한이 없어요. 설정에서 사진 접근을 허용해 주세요',
          ),
        ),
      );
    });

    test('HEIC처럼 프록시가 못 읽는 형식은 고르는 순간 안내한다', () async {
      final PlatformReceiptImagePicker picker = PlatformReceiptImagePicker(
        picker: _FakeImagePicker(
          file: XFile.fromData(_buildHeic(), mimeType: 'image/heic'),
        ),
      );
      await expectLater(
        picker.pick(ReceiptImageSource.gallery),
        throwsA(
          isA<ReceiptImagePickException>().having(
            (ReceiptImagePickException e) => e.message,
            'message',
            contains('JPEG나 PNG 사진을 골라 주세요'),
          ),
        ),
      );
    });
  });

  group('Commit 17: 토스 SDK 카메라·앨범 사진 선택', () {
    test('SDK가 지원되면 앨범 사진을 받은 바이트 그대로 넘긴다', () async {
      final Uint8List bytes = buildTestJpeg();
      final FakeTossBridge bridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: TossImagePickResult(
          status: TossImagePickStatus.picked,
          bytes: bytes,
          mimeType: 'image/jpeg',
        ),
      );
      final FakeReceiptImagePicker fallback = FakeReceiptImagePicker(
        image: pickedImage(buildTestPng(), mimeType: 'image/png'),
      );
      final TossReceiptImagePicker picker = TossReceiptImagePicker(
        bridge: bridge,
        fallback: fallback,
      );

      final PickedReceiptImage? picked = await picker.pick(
        ReceiptImageSource.gallery,
      );

      expect(bridge.pickCalls, <TossImagePickSource>[
        TossImagePickSource.album,
      ]);
      expect(fallback.calls, isEmpty);
      expect(picked, isNotNull);
      expect(picked!.bytes, same(bytes));
      expect(picked.mimeType, 'image/jpeg');
      expect(picked.source, ReceiptImageSource.gallery);
    });

    test('카메라 소스는 카메라 SDK를 부른다', () async {
      final Uint8List bytes = buildTestJpeg();
      final FakeTossBridge bridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: TossImagePickResult(
          status: TossImagePickStatus.picked,
          bytes: bytes,
          mimeType: 'image/jpeg',
        ),
      );
      final FakeReceiptImagePicker fallback = FakeReceiptImagePicker();
      final TossReceiptImagePicker picker = TossReceiptImagePicker(
        bridge: bridge,
        fallback: fallback,
      );

      final PickedReceiptImage? picked = await picker.pick(
        ReceiptImageSource.camera,
      );

      expect(bridge.pickCalls, <TossImagePickSource>[
        TossImagePickSource.camera,
      ]);
      expect(fallback.calls, isEmpty);
      expect(picked!.source, ReceiptImageSource.camera);
    });

    test('SDK를 지원하지 않으면 image_picker로 물러난다', () async {
      final FakeTossBridge bridge = FakeTossBridge(supportsImagePick: false);
      final FakeReceiptImagePicker fallback = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      final TossReceiptImagePicker picker = TossReceiptImagePicker(
        bridge: bridge,
        fallback: fallback,
      );

      final PickedReceiptImage? picked = await picker.pick(
        ReceiptImageSource.camera,
      );

      expect(bridge.pickCalls, isEmpty);
      expect(fallback.calls, <ReceiptImageSource>[ReceiptImageSource.camera]);
      expect(picked, isNotNull);
    });

    test('토스 SDK가 unsupported를 돌려주면 image_picker로 물러난다', () async {
      final FakeTossBridge bridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: const TossImagePickResult(
          status: TossImagePickStatus.unsupported,
        ),
      );
      final FakeReceiptImagePicker fallback = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      final TossReceiptImagePicker picker = TossReceiptImagePicker(
        bridge: bridge,
        fallback: fallback,
      );

      final PickedReceiptImage? picked = await picker.pick(
        ReceiptImageSource.gallery,
      );

      expect(bridge.pickCalls, <TossImagePickSource>[
        TossImagePickSource.album,
      ]);
      expect(fallback.calls, <ReceiptImageSource>[ReceiptImageSource.gallery]);
      expect(picked, isNotNull);
    });

    test('사용자가 그냥 닫으면 null을 돌려주고 fallback을 부르지 않는다', () async {
      final FakeTossBridge bridge = FakeTossBridge(supportsImagePick: true);
      final FakeReceiptImagePicker fallback = FakeReceiptImagePicker(
        image: pickedImage(buildTestJpeg()),
      );
      final TossReceiptImagePicker picker = TossReceiptImagePicker(
        bridge: bridge,
        fallback: fallback,
      );

      expect(await picker.pick(ReceiptImageSource.gallery), isNull);
      expect(bridge.pickCalls, <TossImagePickSource>[
        TossImagePickSource.album,
      ]);
      expect(fallback.calls, isEmpty);
    });

    test('카메라·사진 권한 거부는 사용자가 풀 수 있는 안내로 바꾼다', () async {
      final FakeTossBridge cameraBridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: const TossImagePickResult(
          status: TossImagePickStatus.cameraDenied,
        ),
      );
      await expectLater(
        TossReceiptImagePicker(bridge: cameraBridge)
            .pick(ReceiptImageSource.camera),
        throwsA(
          isA<ReceiptImagePickException>().having(
            (ReceiptImagePickException e) => e.message,
            'message',
            '카메라 권한이 없어요. 설정에서 카메라 접근을 허용해 주세요',
          ),
        ),
      );

      final FakeTossBridge photosBridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: const TossImagePickResult(
          status: TossImagePickStatus.photosDenied,
        ),
      );
      await expectLater(
        TossReceiptImagePicker(bridge: photosBridge)
            .pick(ReceiptImageSource.gallery),
        throwsA(
          isA<ReceiptImagePickException>().having(
            (ReceiptImagePickException e) => e.message,
            'message',
            '사진 보관함 권한이 없어요. 설정에서 사진 접근을 허용해 주세요',
          ),
        ),
      );
    });

    test('프록시가 못 읽는 형식이면 고르는 순간 안내한다', () async {
      final FakeTossBridge bridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: TossImagePickResult(
          status: TossImagePickStatus.picked,
          bytes: _buildHeic(),
          mimeType: 'image/heic',
        ),
      );
      await expectLater(
        TossReceiptImagePicker(bridge: bridge).pick(ReceiptImageSource.gallery),
        throwsA(
          isA<ReceiptImagePickException>().having(
            (ReceiptImagePickException e) => e.message,
            'message',
            contains('JPEG나 PNG 사진을 골라 주세요'),
          ),
        ),
      );
    });

    testWidgets('PLATFORM=toss에서는 토스 SDK로 고른 사진이 프록시로 전송된다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final FakeTossBridge bridge = FakeTossBridge(
        supportsImagePick: true,
        pickResult: TossImagePickResult(
          status: TossImagePickStatus.picked,
          bytes: buildTestJpeg(),
          mimeType: 'image/jpeg',
        ),
      );
      final FakeTransport transport = jsonTransport(successBody());
      await pumpApp(
        tester,
        platform: AppPlatform.toss,
        tossBridge: bridge,
        receiptClient: _configuredClient(transport),
      );

      await _openSourceSheet(tester);
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      expect(bridge.pickCalls, <TossImagePickSource>[
        TossImagePickSource.album,
      ]);
      expect(transport.calls, 1);
      expect(find.text('훠궈 영수증 · 3품목'), findsOneWidget);
    });
  });
}
