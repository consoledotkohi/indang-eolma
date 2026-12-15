import 'account.dart';
import 'currency.dart';
import 'expense.dart';
import 'json_utils.dart';
import 'member.dart';
import 'rate_mode.dart';
import 'rounding_unit.dart';

/// 모임 1건 — 기획서 v1.1 §5 「Party」.
///
/// 걷은 공금·인원·지출·정산 상태를 한 덩어리로 들고 있어, 로컬 저장(오프라인 우선)과
/// 백업 파일이 이 객체 하나로 끝난다. 정산 계산은 [Party]를 읽기만 한다(불변).
class Party {
  const Party({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.members,
    this.isSettled = false,
    this.settledAt,
    this.pooledFundKrw,
    this.expenses = const <Expense>[],
    this.roundingUnit = RoundingUnit.one,
    this.leaderAccount,
    this.currency = CurrencyCodes.krw,
    this.defaultRateMode = RateMode.paymentDate,
    this.defaultExchangeRate,
  });

  factory Party.fromJson(Map<String, Object?> json) {
    return Party(
      id: asString(json['id']),
      title: asString(json['title']),
      createdAt: asDateTimeOrNull(json['createdAt']) ?? DateTime(1970),
      members: <Member>[
        for (final Map<String, Object?> member in asJsonMapList(
          json['members'],
        ))
          Member.fromJson(member),
      ],
      isSettled: asBool(json['isSettled']),
      settledAt: asDateTimeOrNull(json['settledAt']),
      pooledFundKrw: asIntOrNull(json['pooledFundKrw']),
      expenses: <Expense>[
        for (final Map<String, Object?> expense in asJsonMapList(
          json['expenses'],
        ))
          Expense.fromJson(expense),
      ],
      roundingUnit: RoundingUnit.parse(json['roundingUnit']),
      leaderAccount: json['leaderAccount'] == null
          ? null
          : Account.fromJson(asJsonMap(json['leaderAccount'])),
      currency: asString(json['currency'], fallback: CurrencyCodes.krw),
      defaultRateMode: RateMode.parse(json['defaultRateMode']),
      defaultExchangeRate: asDoubleOrNull(json['defaultExchangeRate']),
    );
  }

  /// 로컬 저장용 식별자.
  final String id;

  /// 모임 이름(예: 칭다오 2박3일).
  final String title;

  /// 만든 시각.
  final DateTime createdAt;

  /// 참여자. 순서가 곧 화면 순서이고, 정산 결과도 이 순서를 유지한다.
  final List<Member> members;

  /// 정산 완료로 표시했는지.
  final bool isSettled;

  /// 정산을 마친 시각.
  final DateTime? settledAt;

  /// 걷은 공금 총액(원). 예: 3명 × 150,000 = 450,000.
  ///
  /// 0 또는 null이면 공금 없이 개인 선결제만 있는 모임이다.
  final int? pooledFundKrw;

  /// 이 모임의 지출 목록. 엔진에 따로 넘기지 않으면 이 목록으로 계산한다.
  final List<Expense> expenses;

  /// 정산 절사 단위(1 · 10 · 100원). 기본 1원.
  final RoundingUnit roundingUnit;

  /// 총무 계좌 — 영수증 카드·복사 문구에 표시한다.
  final Account? leaderAccount;

  /// 모임 기본 통화(해외 여행이면 CNY 등). 지출별 통화가 우선한다.
  final String currency;

  /// 모임 기본 환율 방식. 지출마다 덮어쓸 수 있다.
  final RateMode defaultRateMode;

  /// 모임 기본 환율(1 단위당 원). 지출·정산일 환율이 없을 때 마지막 폴백.
  final double? defaultExchangeRate;

  /// 인원 수.
  int get memberCount => members.length;

  /// 걷은 공금 총액(공금이 없으면 0).
  int get poolTotalKrw => pooledFundKrw ?? 0;

  /// 총무 — [Member.isLeader]인 사람. 없으면 null.
  Member? get leader {
    for (final Member member in members) {
      if (member.isLeader) {
        return member;
      }
    }
    return null;
  }

  /// 참여자 id 목록(모임 순서).
  List<String> get memberIds => <String>[for (final Member m in members) m.id];

  /// id로 참여자를 찾는다. 없으면 null.
  Member? memberById(String memberId) {
    for (final Member member in members) {
      if (member.id == memberId) {
        return member;
      }
    }
    return null;
  }

  /// [clearSettledAt]는 "진행 중으로 되돌리기"처럼 값을 지워야 할 때 쓴다
  /// (`settledAt: null`만으로는 기존 값을 지울 수 없다). [clearLeaderAccount]도 같다.
  Party copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    List<Member>? members,
    bool? isSettled,
    DateTime? settledAt,
    bool clearSettledAt = false,
    int? pooledFundKrw,
    List<Expense>? expenses,
    RoundingUnit? roundingUnit,
    Account? leaderAccount,
    bool clearLeaderAccount = false,
    String? currency,
    RateMode? defaultRateMode,
    double? defaultExchangeRate,
  }) {
    return Party(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      members: members ?? this.members,
      isSettled: isSettled ?? this.isSettled,
      settledAt: clearSettledAt ? null : (settledAt ?? this.settledAt),
      pooledFundKrw: pooledFundKrw ?? this.pooledFundKrw,
      expenses: expenses ?? this.expenses,
      roundingUnit: roundingUnit ?? this.roundingUnit,
      leaderAccount: clearLeaderAccount
          ? null
          : (leaderAccount ?? this.leaderAccount),
      currency: currency ?? this.currency,
      defaultRateMode: defaultRateMode ?? this.defaultRateMode,
      defaultExchangeRate: defaultExchangeRate ?? this.defaultExchangeRate,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'createdAt': dateTimeToJson(createdAt),
      if (settledAt != null) 'settledAt': dateTimeToJson(settledAt),
      'isSettled': isSettled,
      if (pooledFundKrw != null) 'pooledFundKrw': pooledFundKrw,
      'members': <Map<String, Object?>>[
        for (final Member member in members) member.toJson(),
      ],
      'expenses': <Map<String, Object?>>[
        for (final Expense expense in expenses) expense.toJson(),
      ],
      'roundingUnit': roundingUnit.json,
      if (leaderAccount != null) 'leaderAccount': leaderAccount?.toJson(),
      'currency': currency,
      'defaultRateMode': defaultRateMode.json,
      if (defaultExchangeRate != null)
        'defaultExchangeRate': defaultExchangeRate,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is Party &&
        other.id == id &&
        other.title == title &&
        other.createdAt == createdAt &&
        other.isSettled == isSettled &&
        other.settledAt == settledAt &&
        other.pooledFundKrw == pooledFundKrw &&
        other.roundingUnit == roundingUnit &&
        other.leaderAccount == leaderAccount &&
        other.currency == currency &&
        other.defaultRateMode == defaultRateMode &&
        other.defaultExchangeRate == defaultExchangeRate &&
        _sameList(members, other.members) &&
        _sameList(expenses, other.expenses);
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    createdAt,
    members.length,
    pooledFundKrw,
    expenses.length,
    roundingUnit,
  );

  @override
  String toString() => 'Party($id, $title, ${members.length}명)';
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
