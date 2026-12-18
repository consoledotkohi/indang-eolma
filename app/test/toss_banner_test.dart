import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/platform/app_clipboard.dart';
import 'package:indang_eolma/core/share/settlement_share_content.dart';
import 'package:indang_eolma/core/share/settlement_sharer.dart';
import 'package:indang_eolma/core/share/toss_settlement_sharer.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/toss/toss_banner_controller.dart';
import 'package:indang_eolma/core/toss/toss_bridge.dart';
import 'package:indang_eolma/platform/app_platform.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_toss_bridge.dart';
import 'support/pump_app.dart';

/// 공유 결과만 돌려주는 가짜 구현 — 토스 빌드에서도 화면의 fallback 분기를 확인한다.
class _FakeSharer implements SettlementSharer {
  _FakeSharer(this.outcome);

  final ShareOutcome outcome;

  @override
  Future<ShareOutcome> share(SettlementShareContent content) async => outcome;
}

/// 아래 안전영역(홈 인디케이터)을 논리 px로 흉내 낸다 — 3배 화면이라 물리 px로 곱한다.
void _useBottomInset(WidgetTester tester, double logicalPx) {
  final double physical = logicalPx * 3;
  tester.view.padding = FakeViewPadding(bottom: physical);
  tester.view.viewPadding = FakeViewPadding(bottom: physical);
  addTearDown(() {
    tester.view.resetPadding();
    tester.view.resetViewPadding();
  });
}

/// 클립보드 요청을 가로채 넣은 글자를 모은다.
List<String> _captureClipboard(WidgetTester tester) {
  final List<String> copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        final Map<Object?, Object?> args =
            call.arguments as Map<Object?, Object?>;
        copied.add('${args['text']}');
      }
      return null;
    },
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });
  return copied;
}

/// 홈 → 모임 상세(원장)까지 연다.
Future<PartyController> _openLedger(
  WidgetTester tester, {
  required FakeTossBridge bridge,
}) async {
  usePhoneSurface(tester);
  final PartyController controller = await pumpApp(
    tester,
    platform: AppPlatform.toss,
    tossBridge: bridge,
  );
  await tester.tap(find.byKey(const Key('home-party-card-sample-chingdao')));
  await tester.pumpAndSettle();
  return controller;
}

/// 홈 → 모임 상세 → 정산 결과.
Future<PartyController> _openSettlement(
  WidgetTester tester, {
  required FakeTossBridge bridge,
}) async {
  final PartyController controller = await _openLedger(tester, bridge: bridge);
  await tester.tap(find.byKey(const Key('ledger-settle')));
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  group('빌드 플랫폼 — PLATFORM dart-define', () {
    test('toss·web·app·default를 구분하고 모르는 값은 기본으로 떨어뜨린다', () {
      expect(AppPlatform.parse('toss'), AppPlatform.toss);
      expect(AppPlatform.parse(' TOSS '), AppPlatform.toss);
      expect(AppPlatform.parse('web'), AppPlatform.web);
      expect(AppPlatform.parse('app'), AppPlatform.app);
      expect(AppPlatform.parse('default'), AppPlatform.standard);
      expect(AppPlatform.parse(''), AppPlatform.standard);
      expect(AppPlatform.parse('unknown'), AppPlatform.standard);

      expect(AppPlatform.toss.isToss, isTrue);
      expect(AppPlatform.standard.isToss, isFalse);
      expect(AppPlatform.web.isToss, isFalse);
      expect(AppPlatform.app.isToss, isFalse);
    });
  });

  group('토스 배너 슬롯 — 일반 빌드에는 광고 공간이 없다', () {
    testWidgets('PLATFORM 미지정·web·app 빌드는 슬롯도 브리지 호출도 없다', (
      WidgetTester tester,
    ) async {
      for (final AppPlatform platform in <AppPlatform>[
        AppPlatform.standard,
        AppPlatform.web,
        AppPlatform.app,
      ]) {
        usePhoneSurface(tester);
        final FakeTossBridge bridge = FakeTossBridge();
        await pumpApp(tester, platform: platform, tossBridge: bridge);

        expect(find.byKey(const Key('toss-banner-slot')), findsNothing);
        expect(
          bridge.attachCount,
          0,
          reason: '${platform.name} 빌드는 배너를 부르지 않는다',
        );
        // 일반 빌드에서는 FAB이 화면 맨 아래(844 - 16)에 그대로 있다.
        final Rect fabRect = tester.getRect(
          find.byKey(const Key('home-new-party')),
        );
        expect(fabRect.bottom, greaterThan(800));
      }
    });
  });

  group('토스 배너 슬롯 — PLATFORM=toss', () {
    testWidgets('광고가 그려지면 88px 자리를 잡고 홈 FAB이 그 자리 위에서 끝난다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      final FakeTossBridge bridge = FakeTossBridge();
      await pumpApp(tester, platform: AppPlatform.toss, tossBridge: bridge);

      expect(bridge.attachCount, 1);
      expect(bridge.lastAdGroupId, TossBannerConfig.adGroupId);
      expect(bridge.lastBottomInset, 0);

      final Finder slot = find.byKey(const Key('toss-banner-slot'));
      expect(slot, findsOneWidget);
      final Rect slotRect = tester.getRect(slot);
      expect(slotRect.height, TossBannerConfig.bannerHeight);
      expect(slotRect.top, 844 - 88);
      expect(slotRect.bottom, 844);

      // FAB(새 모임)이 배너 자리와 겹치지 않는다.
      final Rect fabRect = tester.getRect(
        find.byKey(const Key('home-new-party')),
      );
      expect(fabRect.bottom, lessThanOrEqualTo(slotRect.top));

      // 퀵바(홈 목록 마지막 줄)도 배너 뒤로 숨지 않는다 — 스크롤 목록의 마지막 줄을 끝까지 내려도
      // 홈 화면 자체가 배너 위에서 끝난다.
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final Rect quickRect = tester.getRect(
        find.byKey(const Key('home-quick-scan')),
      );
      expect(quickRect.bottom, lessThanOrEqualTo(slotRect.top));
    });

    testWidgets('아래 안전영역이 있으면 자리가 88px + 안전영역만큼 늘고 JS에도 같은 값을 넘긴다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      _useBottomInset(tester, 34);
      final FakeTossBridge bridge = FakeTossBridge();
      await pumpApp(tester, platform: AppPlatform.toss, tossBridge: bridge);

      expect(bridge.lastBottomInset, 34);
      final Rect slotRect = tester.getRect(
        find.byKey(const Key('toss-banner-slot')),
      );
      expect(slotRect.height, 88 + 34);
      expect(slotRect.bottom, 844);

      final Rect fabRect = tester.getRect(
        find.byKey(const Key('home-new-party')),
      );
      expect(fabRect.bottom, lessThanOrEqualTo(slotRect.top));
    });

    testWidgets('광고 재고가 없거나 실패하면 자리를 접어 빈 공간을 남기지 않는다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      final FakeTossBridge bridge = FakeTossBridge(autoRender: false);
      await pumpApp(tester, platform: AppPlatform.toss, tossBridge: bridge);

      // 렌더를 기다리는 동안은 자리를 미리 잡아 둔다(화면이 튀지 않게).
      expect(find.byKey(const Key('toss-banner-slot')), findsOneWidget);

      bridge.emitRendered();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('toss-banner-slot')), findsOneWidget);

      bridge.emitHidden('no-fill');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('toss-banner-slot')), findsNothing);
      final Rect fabRect = tester.getRect(
        find.byKey(const Key('home-new-party')),
      );
      expect(fabRect.bottom, greaterThan(800));
    });

    testWidgets('브리지가 없으면(로컬 웹 미리보기) 슬롯을 잡지 않는다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      final FakeTossBridge bridge = FakeTossBridge(isAvailable: false);
      await pumpApp(tester, platform: AppPlatform.toss, tossBridge: bridge);

      expect(bridge.attachCount, 0);
      expect(find.byKey(const Key('toss-banner-slot')), findsNothing);
    });

    testWidgets('모임 상세·정산 결과 하단 버튼도 배너 자리 위에서 끝난다', (
      WidgetTester tester,
    ) async {
      final FakeTossBridge bridge = FakeTossBridge();
      await _openLedger(tester, bridge: bridge);

      final Rect slotRect = tester.getRect(
        find.byKey(const Key('toss-banner-slot')),
      );
      // 원장(모임 상세) 하단의 `+ 지출 추가`·`정산 결과 보기` 버튼.
      final Rect settleRect = tester.getRect(
        find.byKey(const Key('ledger-settle')),
      );
      expect(settleRect.bottom, lessThanOrEqualTo(slotRect.top));
      final Rect addRect = tester.getRect(
        find.byKey(const Key('ledger-add-expense')),
      );
      expect(addRect.bottom, lessThanOrEqualTo(slotRect.top));

      // 정산 결과 하단 `공유 영수증 만들기` 버튼.
      await tester.tap(find.byKey(const Key('ledger-settle')));
      await tester.pumpAndSettle();
      final Rect shareCtaRect = tester.getRect(
        find.byKey(const Key('settlement-share-cta')),
      );
      expect(shareCtaRect.bottom, lessThanOrEqualTo(slotRect.top));
    });

    testWidgets('공유 미리보기 하단 버튼도 배너 자리 위에 있고, 토스 공유 시트를 부른다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      final FakeTossBridge bridge = FakeTossBridge();
      await pumpApp(tester, platform: AppPlatform.toss, tossBridge: bridge);
      await tester.tap(
        find.byKey(const Key('home-party-card-sample-chingdao')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ledger-settle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement-share-cta')));
      await tester.pumpAndSettle();

      expect(find.text('공유 미리보기'), findsOneWidget);
      // 토스 빌드에서는 카톡 공유 문구 대신 토스 공유 시트 문구를 쓴다.
      expect(find.text('토스 공유'), findsOneWidget);
      expect(find.text('카톡 공유'), findsNothing);
      expect(find.text('공유하기'), findsOneWidget);
      expect(find.text('카카오톡으로 공유'), findsNothing);

      final Rect slotRect = tester.getRect(
        find.byKey(const Key('toss-banner-slot')),
      );
      final Rect saveRect = tester.getRect(
        find.byKey(const Key('share-save-image')),
      );
      expect(saveRect.bottom, lessThanOrEqualTo(slotRect.top));

      // 기본 공유 구현이 토스 브리지(Share.sendMessage)로 정산 글을 넘긴다.
      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pumpAndSettle();
      expect(bridge.sharedMessages, hasLength(1));
      expect(bridge.sharedMessages.single, contains('[인당얼마] 칭다오 2박3일 여행 정산'));
      expect(find.text('공유 창을 열었어요'), findsOneWidget);
    });

    testWidgets('토스 공유가 안 되면 토스 문구로 fallback 시트를 띄운다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      await pumpApp(
        tester,
        platform: AppPlatform.toss,
        tossBridge: FakeTossBridge(),
        sharer: _FakeSharer(ShareOutcome.unsupported),
      );
      await tester.tap(
        find.byKey(const Key('home-party-card-sample-chingdao')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ledger-settle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement-share-cta')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pumpAndSettle();

      expect(find.text('지금은 공유 창을 열 수 없어요'), findsOneWidget);
      expect(find.text('아래 방법으로 문구를 복사하거나 이미지로 저장해 보내 주세요.'), findsOneWidget);
      expect(find.text('이 브라우저에서는 카톡 공유가 안 열려요'), findsNothing);
    });

    testWidgets('정산 화면 복사 버튼은 토스 SDK 클립보드를 먼저 타고 기본 클립보드는 건드리지 않는다', (
      WidgetTester tester,
    ) async {
      final List<String> platformCopied = _captureClipboard(tester);
      final FakeTossBridge bridge = FakeTossBridge();
      await _openSettlement(tester, bridge: bridge);

      await tester.ensureVisible(
        find.byKey(const Key('settlement-copy-transfers')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement-copy-transfers')));
      await tester.pumpAndSettle();

      expect(bridge.copiedTexts, hasLength(1));
      expect(bridge.copiedTexts.single, contains('지민 → 민수 1,300원'));
      expect(platformCopied, isEmpty);
      expect(find.text('보낼 돈을 복사했어요'), findsOneWidget);
    });
  });

  group('토스 클립보드·공유 헬퍼', () {
    testWidgets('토스 SDK 복사가 거부되면 기본 클립보드로 넘어간다', (WidgetTester tester) async {
      final List<String> copied = _captureClipboard(tester);
      final FakeTossBridge bridge = FakeTossBridge(copyResult: false);

      final bool ok = await copyTextToClipboard(
        '신한은행 110-123-456789 · 민수',
        platform: AppPlatform.toss,
        bridge: bridge,
      );

      expect(ok, isTrue);
      expect(bridge.copiedTexts, <String>['신한은행 110-123-456789 · 민수']);
      expect(copied, <String>['신한은행 110-123-456789 · 민수']);
    });

    testWidgets('토스 SDK가 읽은 클립보드 글을 그대로 돌려준다', (WidgetTester tester) async {
      final FakeTossBridge bridge = FakeTossBridge(readResult: '뭐뭐 5000');
      final String text = await readTextFromClipboard(
        platform: AppPlatform.toss,
        bridge: bridge,
      );
      expect(text, '뭐뭐 5000');
    });

    test('일반 빌드는 토스 브리지를 부르지 않는다', () async {
      final FakeTossBridge bridge = FakeTossBridge(copyResult: true);
      final List<String> copied = <String>[];
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall call,
          ) async {
            if (call.method == 'Clipboard.setData') {
              final Map<Object?, Object?> args =
                  call.arguments as Map<Object?, Object?>;
              copied.add('${args['text']}');
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final bool ok = await copyTextToClipboard(
        '평문',
        platform: AppPlatform.standard,
        bridge: bridge,
      );
      expect(ok, isTrue);
      expect(bridge.copiedTexts, isEmpty);
      expect(copied, <String>['평문']);
    });
  });

  group('TossSettlementSharer — 토스 공유 시트', () {
    final SettlementShareContent content = SettlementShareContent(
      title: '[인당얼마] 칭다오 2박3일 여행 정산',
      description: '2026.12.15 정산 · 3명 · 지출 4건',
      sumLabel: '총 지출',
      sumValue: '453,900원',
      items: const <SettlementShareItem>[
        SettlementShareItem(item: '지민 → 민수', value: '1,300원'),
      ],
      buttonTitle: '정산 결과 보기',
      linkUrl: Uri.parse('https://consoledotkohi.github.io/indang-eolma/'),
    );

    test('평문은 카톡 카드와 같은 내용을 순서대로 적는다', () {
      final String text = content.toPlainText();
      expect(text, contains('[인당얼마] 칭다오 2박3일 여행 정산'));
      expect(text, contains('2026.12.15 정산 · 3명 · 지출 4건'));
      expect(text, contains('지민 → 민수 1,300원'));
      expect(text, contains('총 지출 453,900원'));
      expect(text, contains('https://consoledotkohi.github.io/indang-eolma/'));
    });

    test('공유 시트가 열리면 shared, 미지원·실패는 그대로 돌려준다', () async {
      final FakeTossBridge shared = FakeTossBridge(
        shareResult: TossShareResult.shared,
      );
      expect(
        await TossSettlementSharer(bridge: shared).share(content),
        ShareOutcome.shared,
      );
      expect(shared.sharedMessages.single, content.toPlainText());

      expect(
        await TossSettlementSharer(
          bridge: FakeTossBridge(shareResult: TossShareResult.unsupported),
        ).share(content),
        ShareOutcome.unsupported,
      );
      expect(
        await TossSettlementSharer(
          bridge: FakeTossBridge(shareResult: TossShareResult.failed),
        ).share(content),
        ShareOutcome.failed,
      );
    });
  });
}
