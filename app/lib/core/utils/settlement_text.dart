import '../engine/settlement_engine.dart';
import '../models/models.dart';
import 'formatters.dart';

/// 정산 결과를 글로 옮기는 헬퍼 — 복사·공유가 같은 문구를 쓰게 한곳에 모은다.
///
/// 시안 ④의 `누가 누구에게`, ⑤의 영수증 카드, 그리고 카톡방에 붙일 글이 모두 이
/// 함수들을 거친다. 화면마다 문구를 따로 만들면 금액이 어긋나기 쉽다.
abstract final class SettlementText {
  /// 참여자 이름. 모임에 없는 id면 id를 그대로 쓴다.
  static String memberName(Party party, String memberId) {
    return party.memberById(memberId)?.name ?? memberId;
  }

  /// 이름 + `(총무)`. 총무가 아니면 이름만.
  static String memberNameWithRole(Party party, String memberId) {
    final Member? member = party.memberById(memberId);
    final String name = member?.name ?? memberId;
    return member?.isLeader == true ? '$name (총무)' : name;
  }

  /// 계좌 한 줄 — `신한은행 110-123-456789 · 민수`. 계좌가 없으면 null.
  static String? accountLine(Party party) {
    final Account? account = party.leaderAccount;
    if (account == null) {
      return null;
    }
    final String holder =
        account.holderName ??
        (party.leader?.name ??
            (party.members.isEmpty ? '' : party.members.first.name));
    final String suffix = holder.isEmpty ? '' : ' · $holder';
    return '${account.bankName} ${account.accountNumber}$suffix';
  }

  /// 보낼 돈 목록만 옮긴 글 — ④의 `복사` 버튼.
  ///
  /// ```
  /// 지민 → 민수 2,600원
  /// 지민 → 현우 1,300원
  /// ```
  static String transferDigest({
    required Party party,
    required SettlementResult result,
  }) {
    if (result.transfers.isEmpty) {
      return '주고받을 돈이 없어요';
    }
    final StringBuffer buffer = StringBuffer();
    for (final Transfer transfer in result.transfers) {
      buffer.writeln(
        '${memberName(party, transfer.fromMemberId)} → '
        '${memberName(party, transfer.toMemberId)} '
        '${formatWon(transfer.amountKrw)}',
      );
    }
    final String? account = accountLine(party);
    if (account != null) {
      buffer.write(account);
    }
    return buffer.toString().trimRight();
  }

  /// 적용 환율 요약 — `결제일 3건 · 청구액 1건`.
  ///
  /// 카드 청구액으로 덮은 지출은 환율을 쓰지 않으므로 `청구액`으로 따로 센다.
  /// 외화 지출이 없으면 `원화 지출만 있어요`.
  static String rateSummary({
    required Party party,
    required SettlementResult result,
  }) {
    int direct = 0;
    int charge = 0;
    int payment = 0;
    int settlement = 0;
    for (final Expense expense in party.expenses) {
      if (expense.currency == CurrencyCodes.krw) {
        continue;
      }
      if (expense.krwOverride != null) {
        charge += 1;
        continue;
      }
      switch (expense.rateMode) {
        case RateMode.paymentDate:
          payment += 1;
        case RateMode.settlementDate:
          settlement += 1;
        case RateMode.manual:
          direct += 1;
      }
    }

    final List<String> parts = <String>[
      if (payment > 0) '결제일 $payment건',
      if (settlement > 0) '정산일 $settlement건',
      if (direct > 0) '직접 입력 $direct건',
      if (charge > 0) '청구액 $charge건',
    ];
    return parts.isEmpty ? '원화 지출만 있어요' : parts.join(' · ');
  }

  /// 영수증 아래 작은 주의 문구 — 환율이 추정일 때만 앞줄을 붙인다.
  ///
  /// ```
  /// ※ 환율 추정 — 1 CNY = 195.00~198.00원, 청구액 1건
  /// 정산 후 잔액 합계 0원
  /// ```
  static String receiptRateNote({
    required Party party,
    required SettlementResult result,
    required Map<String, double> rates,
  }) {
    final List<String> lines = <String>[];

    final Map<String, List<double>> byCurrency = <String, List<double>>{};
    for (final Expense expense in party.expenses) {
      if (!result.isEstimatedExpense(expense.id)) {
        continue;
      }
      final double? rate = SettlementEngine.resolveRate(
        expense: expense,
        party: party,
        paymentRates: rates,
        settlementRates: rates,
      );
      if (rate == null) {
        continue;
      }
      byCurrency.putIfAbsent(expense.currency, () => <double>[]).add(rate);
    }

    final List<String> rateParts = <String>[];
    byCurrency.forEach((String currency, List<double> values) {
      values.sort();
      final double min = values.first;
      final double max = values.last;
      final String range = min == max
          ? formatRate(min)
          : '${formatRate(min)}~${formatRate(max)}';
      rateParts.add('1 $currency = $range원');
    });

    final int chargeCount = party.expenses
        .where(
          (Expense expense) =>
              expense.currency != CurrencyCodes.krw &&
              expense.krwOverride != null,
        )
        .length;

    final List<String> head = <String>[
      ...rateParts,
      if (chargeCount > 0) '청구액 $chargeCount건',
    ];
    if (head.isNotEmpty) {
      lines.add('※ 환율 추정 — ${head.join(', ')}');
    }
    if (result.isBalanced) {
      lines.add('정산 후 잔액 합계 ${formatWon(result.balanceSumKrw)}');
    }
    return lines.join('\n');
  }

  /// 영수증 전문 — `텍스트 복사`·공유 훅이 그대로 붙여 넣는 글.
  static String receipt({
    required Party party,
    required SettlementResult result,
    required Map<String, double> rates,
    required DateTime settledOn,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln('[인당얼마] ${party.title} 정산 영수증');
    buffer.writeln(
      '${formatDotDate(settledOn)} 정산 · ${party.memberCount}명 · '
      '지출 ${party.expenses.length}개',
    );
    buffer.writeln();

    for (final Expense expense in party.expenses) {
      final int krw = result.krwOfExpense(expense.id) ?? 0;
      final String round = (expense.roundLabel ?? '').trim();
      final String prefix = round.isEmpty ? '' : '$round ';
      buffer.writeln('$prefix${expense.title} ${formatWon(krw)}');
    }

    buffer.writeln();
    buffer.writeln('총 지출 ${formatWon(result.totalSpentKrw)}');
    buffer.writeln();
    buffer.writeln('참여자별 정산');
    for (final MemberBalance balance in result.balances) {
      final String name = memberNameWithRole(party, balance.memberId);
      final String status = balance.isReceiving
          ? '받음'
          : (balance.isSending ? '보냄' : '정산 완료');
      buffer.writeln('$name $status ${formatWon(balance.netKrw.abs())}');
    }

    if (result.transfers.isNotEmpty) {
      buffer.writeln();
      for (final Transfer transfer in result.transfers) {
        buffer.writeln(
          '${memberName(party, transfer.fromMemberId)} → '
          '${memberName(party, transfer.toMemberId)} '
          '${formatWon(transfer.amountKrw)}',
        );
      }
    }

    final String? account = accountLine(party);
    if (account != null) {
      buffer.writeln();
      buffer.write(account);
      buffer.writeln();
    }

    final String note = receiptRateNote(
      party: party,
      result: result,
      rates: rates,
    );
    if (note.isNotEmpty) {
      buffer.writeln(note);
    }
    buffer.write('인당얼마로 정산했어요');
    return buffer.toString();
  }
}
