import 'json_utils.dart';

/// 모임 참여자 — 기획서 v1.1 §5 「Member」.
///
/// 이름은 사용자가 입력하고(기본값 민수·지민·현우), [isLeader]인 한 명이 총무다.
class Member {
  const Member({
    required this.id,
    required this.name,
    this.isLeader = false,
    this.poolPaidKrw,
    this.emoji,
  });

  factory Member.fromJson(Map<String, Object?> json) {
    return Member(
      id: asString(json['id']),
      name: asString(json['name']),
      isLeader: asBool(json['isLeader']),
      poolPaidKrw: asIntOrNull(json['poolPaidKrw']),
      emoji: json['emoji'] == null ? null : asString(json['emoji']),
    );
  }

  /// 로컬 저장용 식별자(UUID 등). 지출·품목이 이 값을 참조한다.
  final String id;

  /// 화면에 보이는 이름.
  final String name;

  /// 총무 여부. 모임당 한 명이 정상이며, 없으면 엔진이 첫 번째 참여자를 총무로 본다.
  final bool isLeader;

  /// 이 사람이 실제로 낸 공금(원).
  ///
  /// 인당 공금과 다른 예외 납부를 허용하기 위한 값이다. `null`이면
  /// `Party.pooledFundKrw`에서 예외 인원 몫을 뺀 나머지를 인원수로 나눠 배정한다.
  final int? poolPaidKrw;

  /// 영수증 카드에 함께 찍는 이모지(선택).
  final String? emoji;

  /// 이름 첫 글자 — 카드의 동그란 아바타에 쓴다.
  String get initial => name.isEmpty ? '?' : name.substring(0, 1);

  Member copyWith({
    String? id,
    String? name,
    bool? isLeader,
    int? poolPaidKrw,
    String? emoji,
  }) {
    return Member(
      id: id ?? this.id,
      name: name ?? this.name,
      isLeader: isLeader ?? this.isLeader,
      poolPaidKrw: poolPaidKrw ?? this.poolPaidKrw,
      emoji: emoji ?? this.emoji,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'isLeader': isLeader,
      if (poolPaidKrw != null) 'poolPaidKrw': poolPaidKrw,
      if (emoji != null) 'emoji': emoji,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is Member &&
        other.id == id &&
        other.name == name &&
        other.isLeader == isLeader &&
        other.poolPaidKrw == poolPaidKrw &&
        other.emoji == emoji;
  }

  @override
  int get hashCode => Object.hash(id, name, isLeader, poolPaidKrw, emoji);

  @override
  String toString() => 'Member($id, $name, leader: $isLeader)';
}
