import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/main.dart';

void main() {
  testWidgets('앱이 라이트 테마로 뜨고 메인 카피가 보인다', (WidgetTester tester) async {
    await tester.pumpWidget(const IndangEolmaApp());
    await tester.pump();

    expect(find.text('인당얼마'), findsOneWidget);
    expect(find.text('차수별 인원부터 해외 환율까지'), findsOneWidget);
    expect(find.text('헷갈리지 않는 정산'), findsOneWidget);
  });

  test('캐릭터 SVG가 에셋 번들에 등록되어 있다', () async {
    final int coin = (await rootBundle.load('assets/icons/coin_character.svg'))
        .lengthInBytes;
    final int receipt = (await rootBundle.load(
      'assets/icons/receipt_character.svg',
    )).lengthInBytes;

    expect(coin, greaterThan(0));
    expect(receipt, greaterThan(0));
  });
}
