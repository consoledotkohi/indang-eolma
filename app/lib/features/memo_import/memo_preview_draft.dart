import '../../core/models/models.dart';
import '../../core/scan/text_memo_parser.dart';

/// 미리보기 한 줄 - 화면에서 고친 값이 여기에 남는다.
class MemoPreviewDraft {
  MemoPreviewDraft({
    required this.lineNumber,
    required this.raw,
    required this.title,
    required this.amount,
    required this.currency,
    required this.roundLabel,
    required this.participantIds,
  });

  factory MemoPreviewDraft.fromLine(MemoLine line, Party party, String? round) {
    return MemoPreviewDraft(
      lineNumber: line.lineNumber,
      raw: line.raw,
      title: line.title,
      amount: line.amount,
      currency: line.currency,
      // 줄에 `1차` 같은 차수가 없으면 모임의 다음 차수로 넣는다 - 차수 탭에서
      // 빠져 보이지 않게 하고, 필요하면 카드의 차수 알약으로 바꾸거나 지운다.
      roundLabel: line.roundLabel ?? round,
      participantIds: <String>{...party.memberIds},
    );
  }

  /// 원문 줄 번호 - 미리보기 카드의 식별자.
  final int lineNumber;

  /// 붙여넣은 원문(카드 아래 안내에 쓴다).
  final String raw;

  String title;
  double amount;
  String currency;
  String? roundLabel;
  final Set<String> participantIds;
}
