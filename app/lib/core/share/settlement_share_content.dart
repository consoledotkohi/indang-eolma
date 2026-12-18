import 'package:kakao_flutter_sdk_share/kakao_flutter_sdk_share.dart';

import '../models/models.dart';
import '../utils/formatters.dart';
import '../utils/settlement_text.dart';
import 'kakao_app_config.dart';

/// 카톡으로 보낼 피드 카드의 한 줄 — `지민 → 민수` / `1,300원`.
class SettlementShareItem {
  const SettlementShareItem({required this.item, required this.value});

  /// 왼쪽 문구(누가 누구에게, 항목 이름).
  final String item;

  /// 오른쪽 문구(금액, 인원 수).
  final String value;
}

/// 정산 결과를 카톡 카드 글로 옮긴 것 — 위젯 없이 만들고 검사할 수 있다.
///
/// 카드 한 장에 담는 것은 ① 제목(모임명) ② 날짜·인원·지출 건수 ③ 총액과 1인당
/// ④ 계좌(있을 때) ⑤ 송금 요약 ⑥ 웹 데모로 가는 버튼이다. 금액은 모두 영수증
/// ([SettlementText])과 같은 포매터를 거쳐 카드·영수증·복사 문구의 숫자가 어긋나지
/// 않게 한다.
class SettlementShareContent {
  const SettlementShareContent({
    required this.title,
    required this.description,
    required this.sumLabel,
    required this.sumValue,
    required this.items,
    required this.buttonTitle,
    required this.linkUrl,
    this.imageUrl,
  });

  /// 정산 결과 → 카드 글.
  ///
  /// 1인당 금액은 `총 지출 ÷ 참여 인원`을 원 단위로 반올림한 값이다(정산 엔진의
  /// 송금액과는 다를 수 있어 `1인당`이라고만 적는다).
  factory SettlementShareContent.fromSettlement({
    required Party party,
    required SettlementResult result,
    required DateTime settledOn,
    String? linkUrl,
    String? imageUrl,
  }) {
    final int memberCount = party.memberCount;
    final int perPerson = memberCount == 0
        ? result.totalSpentKrw
        : (result.totalSpentKrw / memberCount).round();

    final List<String> description = <String>[
      '${formatDotDate(settledOn)} 정산 · $memberCount명 · '
          '지출 ${party.expenses.length}건',
      '총 ${formatWon(result.totalSpentKrw)} · 1인당 ${formatWon(perPerson)}',
    ];
    final String? account = SettlementText.accountLine(party);
    if (account != null) {
      description.add(account);
    }

    final List<SettlementShareItem> items = <SettlementShareItem>[
      for (final Transfer transfer in result.transfers.take(3))
        SettlementShareItem(
          item:
              '${SettlementText.memberName(party, transfer.fromMemberId)} → '
              '${SettlementText.memberName(party, transfer.toMemberId)}',
          value: formatWon(transfer.amountKrw),
        ),
    ];
    if (items.isEmpty) {
      // 주고받을 돈이 없으면 카드를 비우지 말고 인원·1인당으로 채운다.
      items
        ..add(SettlementShareItem(item: '함께한 인원', value: '$memberCount명'))
        ..add(SettlementShareItem(item: '1인당', value: formatWon(perPerson)));
    }

    final String demoUrl = linkUrl ?? KakaoAppConfig.webDemoUrl;
    return SettlementShareContent(
      title: '[인당얼마] ${party.title} 정산',
      description: description.join('\n'),
      sumLabel: '총 지출',
      sumValue: formatWon(result.totalSpentKrw),
      items: items,
      buttonTitle: '정산 결과 보기',
      linkUrl: Uri.parse(demoUrl),
      imageUrl: Uri.tryParse(imageUrl ?? KakaoAppConfig.feedImageUrl),
    );
  }

  /// `[인당얼마] 칭다오 2박3일 여행 정산`.
  final String title;

  /// 여러 줄 설명 — 날짜·인원, 총액·1인당, 계좌.
  final String description;

  /// 아이템 합계 줄의 이름(`총 지출`).
  final String sumLabel;

  /// 아이템 합계 줄의 값(`453,900원`).
  final String sumValue;

  /// 송금 요약(최대 3줄). 송금이 없으면 인원·1인당으로 채운다.
  final List<SettlementShareItem> items;

  /// 카드 하단 버튼 문구.
  final String buttonTitle;

  /// 버튼이 여는 웹 데모 주소.
  final Uri linkUrl;

  /// 카드 썸네일(없으면 글자만 있는 카드가 된다).
  final Uri? imageUrl;

  /// 카톡 카드 대신 글 그대로 보낼 때 쓰는 평문 — 토스 공유 시트가 받는다.
  ///
  /// 카드와 같은 순서(제목 → 설명 → 송금 요약 → 합계 → 링크)로 적는다.
  String toPlainText() {
    final StringBuffer buffer = StringBuffer()
      ..writeln(title)
      ..writeln(description);
    for (final SettlementShareItem item in items) {
      buffer.writeln('${item.item} ${item.value}');
    }
    buffer
      ..writeln('$sumLabel $sumValue')
      ..writeln(linkUrl.toString());
    return buffer.toString().trimRight();
  }

  /// 카카오 SDK가 받는 피드 템플릿으로 바꾼다.
  ///
  /// 링크는 `web_url`·`mobile_web_url` 둘 다 같은 데모 주소다. 앱이 아직 마켓에
  /// 없어서 `android_execution_params` 같은 앱 실행 값은 넣지 않는다.
  FeedTemplate toFeedTemplate() {
    final Link link = Link(webUrl: linkUrl, mobileWebUrl: linkUrl);
    return FeedTemplate(
      content: Content(
        title: title,
        description: description,
        imageUrl: imageUrl,
        link: link,
      ),
      itemContent: ItemContent(
        items: <ItemInfo>[
          for (final SettlementShareItem item in items)
            ItemInfo(item: item.item, itemOp: item.value),
        ],
        sum: sumLabel,
        sumOp: sumValue,
      ),
      buttons: <Button>[Button(title: buttonTitle, link: link)],
    );
  }
}
