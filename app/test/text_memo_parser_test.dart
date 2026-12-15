import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/scan/text_memo_parser.dart';

/// 파서 단위 테스트 — Flutter 위젯 없이 문자열만 본다.
void main() {
  group('메모 일괄 파서 — 줄 = 지출 1건', () {
    test('브리프의 3줄 메모를 그대로 읽는다', () {
      final MemoParseResult result = TextMemoParser.parse(
        TextMemoParser.exampleText,
      );

      expect(result.lines.length, 3);
      expect(result.unparsedLines, isEmpty);
      expect(result.lines.map((MemoLine line) => line.title), <String>[
        '뭐뭐',
        '올영',
        '밥밥',
      ]);
      expect(result.lines.map((MemoLine line) => line.amount), <double>[
        5000,
        10384390,
        393939,
      ]);
      for (final MemoLine line in result.lines) {
        expect(line.currency, CurrencyCodes.krw);
        expect(line.roundLabel, isNull);
      }
      expect(result.lines.first.lineNumber, 1);
      expect(result.lines.last.lineNumber, 3);
    });

    test('빈 줄은 건너뛰고 줄 번호는 원문 기준으로 남는다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '\n뭐뭐 5000\n\n   \n밥밥 7000\n',
      );

      expect(result.lines.length, 2);
      expect(result.lines.first.lineNumber, 2);
      expect(result.lines.last.lineNumber, 5);
      expect(result.unparsedLines, isEmpty);
    });

    test('천 단위 쉼표와 큰 금액을 읽는다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '올영 10,384,390\n호텔 1,250,000원',
      );

      expect(result.lines[0].amount, 10384390);
      expect(result.lines[0].title, '올영');
      expect(result.lines[1].amount, 1250000);
      expect(result.lines[1].title, '호텔');
    });

    test('원·위안·엔·달러·대만달러 단위를 통화로 바꾼다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '커피 5,000원\n'
        '훠궈 100위안\n'
        '라멘 1,200엔\n'
        '버블티 250 대만달러\n'
        '택시 12달러\n'
        '면세점 45 USD\n'
        '훠궈 100 CNY\n'
        '커피 12.50달러',
      );

      expect(result.lines.map((MemoLine line) => line.currency), <String>[
        CurrencyCodes.krw,
        CurrencyCodes.cny,
        CurrencyCodes.jpy,
        CurrencyCodes.twd,
        CurrencyCodes.usd,
        CurrencyCodes.usd,
        CurrencyCodes.cny,
        CurrencyCodes.usd,
      ]);
      expect(result.lines.map((MemoLine line) => line.amount), <double>[
        5000,
        100,
        1200,
        250,
        12,
        45,
        100,
        12.5,
      ]);
      expect(result.lines.map((MemoLine line) => line.title), <String>[
        '커피',
        '훠궈',
        '라멘',
        '버블티',
        '택시',
        '면세점',
        '훠궈',
        '커피',
      ]);
    });

    test('통화 표시가 없으면 모임 기본 통화를 쓴다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '훠궈 100\n맥주 20 CNY',
        defaultCurrency: CurrencyCodes.cny,
      );

      expect(result.lines[0].currency, CurrencyCodes.cny);
      expect(result.lines[0].amount, 100);
      // 줄에 적힌 통화가 있으면 그쪽이 이긴다.
      expect(result.lines[1].currency, CurrencyCodes.cny);
      expect(result.lines[1].title, '맥주');
    });

    test('불릿과 차수 접두사를 떼어 낸다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '- 뭐뭐 5000\n'
        '• 올영 3000\n'
        '* 밥밥 7000\n'
        '1. 커피 2500\n'
        '1차 뭐뭐 5000\n'
        '2차: 밥밥 30000\n'
        '[3차] 택시 12000',
      );

      expect(result.lines.map((MemoLine line) => line.title), <String>[
        '뭐뭐',
        '올영',
        '밥밥',
        '커피',
        '뭐뭐',
        '밥밥',
        '택시',
      ]);
      expect(result.lines.map((MemoLine line) => line.roundLabel), <String?>[
        null,
        null,
        null,
        null,
        '1차',
        '2차',
        '3차',
      ]);
    });

    test('카드 승인 문자 한 줄은 가게 이름만 제목으로 남는다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '[신한카드] 12/15 19:32 45,000원 일시불 스타벅스\n'
        '[삼성카드] 승인 12,000원 12/15 12:10 김밥천국\n'
        '신한카드 해외승인 12/15 12:30 USD 12.50 스타벅스',
      );

      expect(result.unparsedLines, isEmpty);
      expect(result.lines.length, 3);
      expect(result.lines[0].title, '스타벅스');
      expect(result.lines[0].amount, 45000);
      expect(result.lines[0].currency, CurrencyCodes.krw);
      expect(result.lines[1].title, '김밥천국');
      expect(result.lines[1].amount, 12000);
      expect(result.lines[2].title, '스타벅스');
      expect(result.lines[2].amount, 12.5);
      expect(result.lines[2].currency, CurrencyCodes.usd);
    });

    test('날짜·시간·수량 숫자는 금액으로 보지 않는다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '12/15 19:32 스타벅스 4,500원\n'
        '커피 4500 2잔\n'
        '숙소 3박 300000원',
      );

      expect(result.lines[0].amount, 4500);
      expect(result.lines[0].title, '스타벅스');
      expect(result.lines[1].amount, 4500);
      expect(result.lines[1].title, '커피 2잔');
      expect(result.lines[2].amount, 300000);
      expect(result.lines[2].title, '숙소 3박');
    });

    test('금액이 없는 줄은 버리지 않고 사유와 함께 돌려준다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '뭐뭐 5000\n점심은 김밥\n밥밥 393939',
      );

      expect(result.lines.length, 2);
      expect(result.unparsedLines.length, 1);
      final MemoUnparsedLine skipped = result.unparsedLines.single;
      expect(skipped.lineNumber, 2);
      expect(skipped.raw, '점심은 김밥');
      expect(skipped.reason, TextMemoParser.reasonNoAmount);
    });

    test('합계 줄은 두 번 세지 않도록 건너뛰고 알린다', () {
      final MemoParseResult result = TextMemoParser.parse(
        '뭐뭐 5000\n밥밥 3000\n합계 8,000원',
      );

      expect(result.lines.length, 2);
      expect(
        result.unparsedLines.single.reason,
        TextMemoParser.reasonTotalLine,
      );
      expect(result.unparsedLines.single.raw, '합계 8,000원');
    });

    test('빈 문자열과 불릿만 있는 줄은 아무것도 만들지 않는다', () {
      final MemoParseResult empty = TextMemoParser.parse('');
      expect(empty.isEmpty, isTrue);
      expect(empty.unparsedLines, isEmpty);

      final MemoParseResult bullets = TextMemoParser.parse('-\n•\n');
      expect(bullets.isEmpty, isTrue);
      expect(bullets.unparsedLines, isEmpty);
    });

    test('금액만 있는 줄은 기본 이름을 붙여 살린다', () {
      final MemoParseResult result = TextMemoParser.parse('5000\n7000');

      expect(result.lines.length, 2);
      expect(result.lines[0].title, '지출 1');
      expect(result.lines[1].title, '지출 2');
      expect(result.lines[1].amount, 7000);
    });
  });
}
