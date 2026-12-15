import '../models/models.dart';

/// 지출의 실제 참여자 id — `participantIds`가 비어 있으면 모임 인원 전원.
///
/// 정산 엔진(`SettlementEngine`)도 같은 규칙을 쓴다. 화면에서 칩을 그릴 때
/// 엔진과 다른 집합을 보여 주면 토글이 어긋나므로 이 함수 하나만 쓴다.
List<String> effectiveParticipantIds(Party party, Expense expense) {
  if (expense.participantIds.isEmpty) {
    return party.memberIds;
  }
  return expense.participantIds;
}

/// 지출에 붙은 차수 라벨을 화면 순서로 돌려준다.
///
/// `1차 < 2차 < 10차`처럼 숫자를 먼저 보고, 숫자가 없는 라벨은 뒤에 가나다순으로 붙인다.
List<String> orderedRoundLabels(List<Expense> expenses) {
  final Set<String> labels = <String>{};
  for (final Expense expense in expenses) {
    final String label = (expense.roundLabel ?? '').trim();
    if (label.isNotEmpty) {
      labels.add(label);
    }
  }
  final List<String> ordered = labels.toList();
  ordered.sort((String a, String b) {
    final int? left = _roundNumber(a);
    final int? right = _roundNumber(b);
    if (left != null && right != null && left != right) {
      return left.compareTo(right);
    }
    if (left != null && right == null) {
      return -1;
    }
    if (left == null && right != null) {
      return 1;
    }
    return a.compareTo(b);
  });
  return ordered;
}

/// 차수 라벨의 숫자(`3차` → 3). 숫자가 없으면 null.
int? _roundNumber(String label) {
  final RegExpMatch? match = RegExp(r'\d+').firstMatch(label);
  if (match == null) {
    return null;
  }
  return int.tryParse(match.group(0)!);
}
