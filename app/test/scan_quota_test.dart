import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';
import 'package:indang_eolma/core/scan/scan_quota.dart';
import 'package:indang_eolma/core/state/scan_quota_controller.dart';
import 'package:indang_eolma/core/storage/app_prefs.dart';
import 'package:indang_eolma/features/scan_review/scan_review_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';
import 'support/jpeg_fixture.dart';
import 'support/pump_app.dart';

/// 파일 없이 원문을 들고 있는 설정 — 날짜 판단은 주입한 시계로 한다.
class _MemoryJsonPrefs extends JsonAppPrefs {
  _MemoryJsonPrefs({super.clock});

  /// 저장된 원문(settings.json과 같은 모양).
  String? stored;

  @override
  Future<String?> readStored() async => stored;

  @override
  Future<void> writeStored(String raw) async {
    stored = raw;
  }
}

const String _chingdao = 'sample-chingdao';

/// 프록시 응답 본문 — `rateLimit`을 함께 담는다.
String _bodyWithLimit({int limit = 10, int remaining = 4}) {
  return jsonEncode(<String, Object?>{
    'ok': true,
    'storeName': '이자카야',
    'currency': 'KRW',
    'items': <Map<String, Object?>>[
      <String, Object?>{'name': '사케', 'quantity': 2, 'unitAmount': 800},
    ],
    'totalAmount': 1600,
    'rateLimit': <String, Object?>{
      'limit': limit,
      'remaining': remaining,
      'resetSeconds': 3600,
    },
  });
}

/// 검수 화면을 사진과 함께 직접 연다 — 프록시 호출 경로를 확인한다.
Future<void> _pushScanWithImage(
  WidgetTester tester,
  ReceiptProxyClient client,
) async {
  final NavigatorState navigator = tester.state<NavigatorState>(
    find.byType(Navigator).first,
  );
  unawaited(
    navigator.push(
      ScanReviewScreen.route(
        _chingdao,
        client: client,
        imageBytes: buildTestJpeg(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 홈 → 모임 상세 → 지출 추가 시트 → 영수증 스캔 탭.
Future<void> _openScanTab(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('home-party-card-$_chingdao')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('ledger-add-expense')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('add-expense-tab-scan')));
  await tester.pumpAndSettle();
}

void main() {
  group('ScanQuota — 한도와 문구', () {
    test('남은 횟수와 배지 문구', () {
      expect(const ScanQuota().remainingLabel, '오늘 10/10회 남음');
      expect(const ScanQuota().reviewLabel, '오늘 남은 스캔 10/10회');
      expect(const ScanQuota(used: 9).remainingLabel, '오늘 1/10회 남음');
      expect(const ScanQuota(used: 9).isLowOnQuota, isTrue);
      expect(const ScanQuota(used: 10).remainingLabel, '오늘 한도 소진 · 내일 초기화');
      expect(const ScanQuota(used: 10).isExhausted, isTrue);
      // 한도를 넘겨 세도 0 아래로 내려가지 않는다.
      expect(const ScanQuota(used: 12).remaining, 0);
    });

    test('한 번 쓰기와 서버 값 맞추기', () {
      expect(const ScanQuota(used: 3).usedOnce(), const ScanQuota(used: 4));
      expect(
        const ScanQuota(used: 10).usedOnce(),
        const ScanQuota(used: 10),
        reason: '한도를 넘겨 세지 않는다',
      );
      expect(
        ScanQuota.synced(limit: 10, remaining: 4),
        const ScanQuota(used: 6),
      );
      expect(ScanQuota.synced(limit: 10, remaining: 0).isExhausted, isTrue);
      // 이상한 값도 기본 한도 안으로 들어온다.
      expect(ScanQuota.synced(limit: 0, remaining: -3), const ScanQuota());
    });
  });

  group('AppPrefs — 오늘 스캔 사용량 저장', () {
    test('날짜와 함께 저장하고, 같은 날이면 그대로 읽는다', () async {
      final DateTime now = DateTime(2026, 12, 17, 9, 30);
      final _MemoryJsonPrefs prefs = _MemoryJsonPrefs(clock: () => now);

      expect(prefs.scanQuota, const ScanQuota(), reason: '아직 쓴 기록이 없다');
      await prefs.setScanQuota(const ScanQuota(used: 3));
      expect(prefs.scanQuota, const ScanQuota(used: 3));
      expect(
        prefs.values[JsonAppPrefs.scanQuotaKey],
        isA<Map<String, Object?>>(),
      );

      // 파일을 다시 읽어도 같은 날이면 그대로다.
      final _MemoryJsonPrefs reloaded = _MemoryJsonPrefs(clock: () => now)
        ..stored = prefs.stored;
      await reloaded.load();
      expect(reloaded.scanQuota, const ScanQuota(used: 3));

      // 스캔 사용량을 써도 첫 실행 가이드 설정이 함께 지워지지 않는다.
      await reloaded.setOnboardingCompleted(true);
      expect(reloaded.onboardingCompleted, isTrue);
      expect(reloaded.scanQuota, const ScanQuota(used: 3));
    });

    test('날짜가 바뀌면 0회에서 다시 시작한다', () async {
      DateTime now = DateTime(2026, 12, 17, 23, 50);
      final _MemoryJsonPrefs prefs = _MemoryJsonPrefs(clock: () => now);
      await prefs.setScanQuota(const ScanQuota(used: 10));
      expect(prefs.scanQuota.isExhausted, isTrue);

      now = DateTime(2026, 12, 18, 0, 5);
      expect(prefs.scanQuota, const ScanQuota(), reason: '자정이 지나면 새 한도');
    });
  });

  group('ScanQuotaController — 스캔할 때마다 줄어든다', () {
    test('로컬로 세고, 서버 값이 오면 그 값으로 맞춘다', () async {
      final MemoryAppPrefs prefs = MemoryAppPrefs(
        scanQuota: const ScanQuota(used: 7),
      );
      final ScanQuotaController controller = ScanQuotaController(prefs: prefs);
      controller.refresh();
      expect(controller.quota.remaining, 3);

      int notified = 0;
      controller.addListener(() => notified += 1);

      await controller.recordScan();
      expect(controller.quota, const ScanQuota(used: 8));
      expect(prefs.scanQuota, const ScanQuota(used: 8));
      expect(notified, 1);

      // 프록시가 4회 남았다고 하면 그것이 기준이다.
      await controller.syncFromServer(limit: 10, remaining: 4);
      expect(controller.quota, const ScanQuota(used: 6));
      expect(prefs.scanQuota.used, 6);
      expect(notified, 2);

      // 같은 값이면 다시 그리지 않는다.
      await controller.syncFromServer(limit: 10, remaining: 4);
      expect(notified, 2);
    });
  });

  group('UI — 오늘 남은 스캔 횟수', () {
    testWidgets('지출 추가 시트의 영수증 스캔 탭에 남은 횟수 배지가 뜬다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await _openScanTab(tester);

      expect(textOf(tester, const Key('scan-quota-label')), '오늘 10/10회 남음');
      expect(find.text('1일 10회 · 사진 1장당 1회'), findsOneWidget);
      expect(find.byKey(const Key('add-expense-scan')), findsOneWidget);
    });

    testWidgets('쓴 만큼 줄어든 배지를 보여 준다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        prefs: MemoryAppPrefs(
          onboardingCompleted: true,
          scanQuota: const ScanQuota(used: 9),
        ),
      );
      await _openScanTab(tester);

      expect(textOf(tester, const Key('scan-quota-label')), '오늘 1/10회 남음');
      expect(find.byKey(const Key('add-expense-scan')), findsOneWidget);
    });

    testWidgets('한도를 다 쓴 날은 배지와 함께 스캔 버튼이 잠긴다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        prefs: MemoryAppPrefs(
          onboardingCompleted: true,
          scanQuota: const ScanQuota(used: 10),
        ),
      );
      await _openScanTab(tester);

      expect(
        textOf(tester, const Key('scan-quota-label')),
        '오늘 한도 소진 · 내일 초기화',
      );
      expect(find.text('0시에 다시 채워져요'), findsOneWidget);
      expect(find.text('오늘 스캔을 다 썼어요'), findsOneWidget);
      final FilledButton button = tester.widget<FilledButton>(
        find.byKey(const Key('add-expense-scan')),
      );
      expect(button.onPressed, isNull, reason: '한도를 다 쓰면 스캔을 열지 않는다');
    });

    testWidgets('한도를 다 쓴 날 홈 퀵바로는 검수 화면을 열지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        prefs: MemoryAppPrefs(
          onboardingCompleted: true,
          scanQuota: const ScanQuota(used: 10),
        ),
      );
      await tester.tap(find.text('영수증 스캔'));
      await tester.pumpAndSettle();

      expect(find.text('오늘 스캔 10회를 다 썼어요 · 내일 다시 채워져요'), findsOneWidget);
      expect(find.text('훠궈 영수증 · 3품목'), findsNothing);
    });

    testWidgets('검수 화면은 오늘 남은 스캔을 한 줄로 보여 준다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await tester.tap(find.text('영수증 스캔'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-source-sample')));
      await tester.pumpAndSettle();

      // 샘플 영수증으로 연 것도 1회로 세므로 9회가 남는다.
      expect(
        textOf(tester, const Key('scan-review-quota-label')),
        '오늘 남은 스캔 9/10회',
      );
    });

    testWidgets('프록시가 알려 준 남은 횟수로 배지를 맞춘다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);

      await _pushScanWithImage(
        tester,
        ReceiptProxyClient(
          baseUrl: 'https://proxy.example.workers.dev',
          transport: jsonTransport(_bodyWithLimit(remaining: 4)),
        ),
      );

      expect(find.text('이자카야 영수증 · 1품목'), findsOneWidget);
      expect(
        textOf(tester, const Key('scan-review-quota-label')),
        '오늘 남은 스캔 4/10회',
      );
    });

    testWidgets('한도 초과(429) 응답이면 남은 횟수를 0으로 맞춘다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);

      await _pushScanWithImage(
        tester,
        ReceiptProxyClient(
          baseUrl: 'https://proxy.example.workers.dev',
          transport: jsonTransport(
            jsonEncode(<String, Object?>{
              'ok': false,
              'error': 'rate_limited',
              'message': '오늘 영수증 스캔 횟수를 다 썼어요. 내일 다시 시도해 주세요',
              'rateLimit': <String, Object?>{
                'limit': 10,
                'remaining': 0,
                'resetSeconds': 3600,
              },
            }),
            statusCode: 429,
          ),
        ),
      );

      expect(find.text('오늘 영수증 스캔 횟수를 다 썼어요. 내일 다시 시도해 주세요'), findsOneWidget);
      // 앱이 센 값이 아니라 서버가 알려 준 한도(0회)로 맞춰 둔다.
      await tester.tap(find.byKey(const Key('scan-review-back')));
      await tester.pumpAndSettle();
      await _openScanTab(tester);
      expect(
        textOf(tester, const Key('scan-quota-label')),
        '오늘 한도 소진 · 내일 초기화',
      );
    });
  });
}
