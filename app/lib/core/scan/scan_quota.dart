/// 영수증 스캔 1일 한도와 오늘 남은 횟수 — 순수 Dart(Flutter 없음).
///
/// 앱은 프록시가 내려주는 `rateLimit`(`limit` · `remaining`)을 이 값으로 옮겨 두고,
/// 프록시 응답이 없을 때(데모 모드·오프라인·호출 실패)는 로컬에서 한 번씩 세어 같은
/// 배지를 보여 준다. 오늘 쓴 횟수는 `AppPrefs`(`settings.json`의 `scanQuota`)에
/// 날짜와 함께 남기므로, 날짜가 바뀌면 0회에서 다시 시작한다.
library;

import '../models/json_utils.dart';

/// 1일 스캔 한도와 오늘 쓴 횟수.
class ScanQuota {
  const ScanQuota({this.used = 0, this.limit = dailyLimit});

  /// 프록시가 알려 준 남은 횟수로 맞춘 값을 만든다 — 서버가 기준이다.
  ///
  /// 이상한 값([limit]이 0 이하, [remaining]이 음수)은 무시하고 기본값을 둔다 —
  /// 서버 응답이 깨졌다고 오늘 한도를 다 쓴 것으로 보지 않는다.
  factory ScanQuota.synced({required int limit, required int remaining}) {
    if (limit <= 0 || remaining < 0) {
      return const ScanQuota();
    }
    final int safeRemaining = remaining.clamp(0, limit);
    return ScanQuota(limit: limit, used: limit - safeRemaining);
  }

  /// 저장된 값을 읽는다. 값이 없거나 이상하면 0회/기본 한도.
  factory ScanQuota.fromJson(Map<String, Object?> json) {
    final int limit = asInt(json['limit'], fallback: dailyLimit);
    final int used = asInt(json['used'], fallback: 0);
    final int safeLimit = limit > 0 ? limit : dailyLimit;
    return ScanQuota(limit: safeLimit, used: used.clamp(0, safeLimit));
  }

  /// 앱과 프록시의 기본 1일 한도(프록시 `RATE_LIMIT_PER_DAY`).
  static const int dailyLimit = 10;

  /// 오늘 쓴 횟수(0 이상).
  final int used;

  /// 오늘 쓸 수 있는 횟수(1 이상).
  final int limit;

  /// 오늘 남은 횟수.
  int get remaining => used >= limit ? 0 : limit - used;

  /// 오늘 한도를 다 썼는지.
  bool get isExhausted => remaining == 0;

  /// 한도가 얼마 남지 않았는지 — 배지 색을 주의 색으로 바꾼다.
  bool get isLowOnQuota => !isExhausted && remaining <= 2;

  /// 시트 배지 문구 — `오늘 9/10회 남음` · `오늘 한도 소진 · 내일 초기화`.
  String get remainingLabel =>
      isExhausted ? '오늘 한도 소진 · 내일 초기화' : '오늘 $remaining/$limit회 남음';

  /// 검수 화면 한 줄 — `오늘 남은 스캔 9/10회`.
  String get reviewLabel => '오늘 남은 스캔 $remaining/$limit회';

  /// 한 번 쓴 값.
  ScanQuota usedOnce() => withUsed(used + 1);

  /// 쓴 횟수를 [value]로 맞춘다(0~[limit] 밖의 값은 잘라 낸다).
  ScanQuota withUsed(int value) =>
      ScanQuota(limit: limit, used: value.clamp(0, limit));

  /// 파일에 쓰는 모양 — 날짜는 `AppPrefs`가 함께 적는다.
  Map<String, Object?> toJson() => <String, Object?>{
    'used': used,
    'limit': limit,
  };

  @override
  bool operator ==(Object other) =>
      other is ScanQuota && other.used == used && other.limit == limit;

  @override
  int get hashCode => Object.hash(used, limit);

  @override
  String toString() => 'ScanQuota($used/$limit)';
}
