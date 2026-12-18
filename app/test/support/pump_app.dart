import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/scan/receipt_image_picker.dart';
import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';
import 'package:indang_eolma/core/share/settlement_sharer.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/storage/app_prefs.dart';
import 'package:indang_eolma/core/storage/party_repository.dart';
import 'package:indang_eolma/core/toss/toss_bridge.dart';
import 'package:indang_eolma/main.dart';
import 'package:indang_eolma/platform/app_platform.dart';
import 'package:material_ui/material_ui.dart';

/// 테스트용 앱 실행 — 파일 없이 메모리 저장소로 띄운다.
///
/// 실제 저장 경로(path_provider)는 위젯 테스트에서 플러그인이 없어 쓸 수 없으므로,
/// [PartyRepository.memory]로 샘플 모임만 넣고 홈 화면을 띄운다.
///
/// [prefs]를 주지 않으면 최초 실행 가이드를 이미 본 상태(`onboardingCompleted: true`)로
/// 띄워, 온보딩을 확인하는 테스트가 아닌 한 홈 화면에서 시작한다.
///
/// [imagePicker]·[receiptClient]를 주면 사진 선택과 프록시 전송을 플랫폼 없이 확인한다.
/// [sharer]를 주면 카카오 SDK 없이 공유 결과만 바꿔 가며 화면을 확인한다.
Future<PartyController> pumpApp(
  WidgetTester tester, {
  bool seedSamples = true,
  AppPrefs? prefs,
  ReceiptImagePicker? imagePicker,
  ReceiptProxyClient? receiptClient,
  SettlementSharer? sharer,
  AppPlatform? platform,
  TossBridge? tossBridge,
}) async {
  final PartyController controller = PartyController(
    PartyRepository.memory(seedSamples: seedSamples),
  );
  await controller.load();
  await tester.pumpWidget(
    IndangEolmaApp(
      controller: controller,
      prefs: prefs ?? MemoryAppPrefs(onboardingCompleted: true),
      imagePicker: imagePicker,
      receiptClient: receiptClient,
      settlementSharer: sharer,
      platform: platform,
      tossBridge: tossBridge,
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// 아이폰 14 크기(390 × 844)의 화면을 흉내 낸다.
void usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 세로로 긴 화면 — 모임 상세처럼 스크롤이 긴 화면을 한 번에 보고 누를 때 쓴다.
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 키가 붙은 Text의 문자열 — `Text.rich`(TextSpan)도 평문으로 돌려준다.
String textOf(WidgetTester tester, Key key) {
  final Text widget = tester.widget<Text>(find.byKey(key));
  return widget.data ?? widget.textSpan?.toPlainText() ?? '';
}
