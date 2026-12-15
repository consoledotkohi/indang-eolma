import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/storage/party_repository.dart';
import 'package:indang_eolma/main.dart';
import 'package:material_ui/material_ui.dart';

/// 테스트용 앱 실행 — 파일 없이 메모리 저장소로 띄운다.
///
/// 실제 저장 경로(path_provider)는 위젯 테스트에서 플러그인이 없어 쓸 수 없으므로,
/// [PartyRepository.memory]로 샘플 모임만 넣고 홈 화면을 띄운다.
Future<PartyController> pumpApp(
  WidgetTester tester, {
  bool seedSamples = true,
}) async {
  final PartyController controller = PartyController(
    PartyRepository.memory(seedSamples: seedSamples),
  );
  await controller.load();
  await tester.pumpWidget(IndangEolmaApp(controller: controller));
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
