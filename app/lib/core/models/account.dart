import 'json_utils.dart';

/// 정산 받을 계좌 — 기획서 v1.1 §8 ⑤ 「총무 계좌(정산 카드에 표시)」.
///
/// 계좌번호는 기기 밖으로 내보내지 않는다. 영수증 카드·복사 문구에만 쓴다.
class Account {
  const Account({
    required this.bankName,
    required this.accountNumber,
    this.holderName,
  });

  factory Account.fromJson(Map<String, Object?> json) {
    return Account(
      bankName: asString(json['bankName']),
      accountNumber: asString(json['accountNumber']),
      holderName: json['holderName'] == null
          ? null
          : asString(json['holderName']),
    );
  }

  /// 은행 이름(예: 신한은행).
  final String bankName;

  /// 계좌번호(하이픈 포함 원문 그대로).
  final String accountNumber;

  /// 예금주. 비어 있으면 화면에서 총무 이름을 쓴다.
  final String? holderName;

  Account copyWith({
    String? bankName,
    String? accountNumber,
    String? holderName,
  }) {
    return Account(
      bankName: bankName ?? this.bankName,
      accountNumber: accountNumber ?? this.accountNumber,
      holderName: holderName ?? this.holderName,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'bankName': bankName,
      'accountNumber': accountNumber,
      if (holderName != null) 'holderName': holderName,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is Account &&
        other.bankName == bankName &&
        other.accountNumber == accountNumber &&
        other.holderName == holderName;
  }

  @override
  int get hashCode => Object.hash(bankName, accountNumber, holderName);

  @override
  String toString() => 'Account($bankName $accountNumber)';
}
