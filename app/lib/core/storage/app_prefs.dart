import 'dart:convert';

import '../models/json_utils.dart';
import '../scan/scan_quota.dart';
import 'app_prefs_io.dart'
    if (dart.library.js_interop) 'app_prefs_web.dart'
    as impl;

/// 앱 설정 — 최초 실행 가이드를 보여 줬는지 같은 가벼운 값만 담는다.
///
/// 모임·지출 같은 정산 데이터는 각각 `PartyRepository`·`DraftRepository`가 맡고,
/// 여기는 화면 흐름을 정하는 스위치만 둔다. 웹 빌드에 `dart:io`가 섞이지 않도록
/// 모바일은 `settings.json` 파일(`app_prefs_io.dart`), 웹은 `localStorage`
/// (`app_prefs_web.dart`)로 나눠 조건부 import로 고른다.
abstract interface class AppPrefs {
  /// 저장된 값을 읽는다. 앱 시작 때 한 번 부른다.
  Future<void> load();

  /// 최초 실행 가이드를 마쳤는지(건너뛰기도 마친 것으로 본다).
  bool get onboardingCompleted;

  /// 최초 실행 가이드를 마쳤음을 저장한다.
  Future<void> setOnboardingCompleted(bool value);

  /// 오늘 쓴 영수증 스캔 횟수와 한도 — 날짜가 바뀌었으면 0회로 돌아온다.
  ScanQuota get scanQuota;

  /// 오늘의 스캔 사용량을 오늘 날짜와 함께 저장한다.
  Future<void> setScanQuota(ScanQuota quota);
}

/// 플랫폼 설정 저장소를 만든다 — 모바일은 앱 폴더의 `settings.json`, 웹은 `localStorage`.
Future<AppPrefs> createAppPrefs() => impl.createAppPrefs();

/// JSON 한 벌로 설정을 읽고 쓰는 공통 부분.
///
/// 설정 하나가 늘어도 저장 포맷(`{"onboardingCompleted": true}`)에 키만 더하면 되고,
/// 읽다 실패하면 기본값으로 시작해 앱을 막지 않는다.
abstract class JsonAppPrefs implements AppPrefs {
  JsonAppPrefs({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// 최초 실행 가이드 완료 여부를 담는 키.
  static const String onboardingKey = 'onboardingCompleted';

  /// 오늘 스캔 사용량을 담는 키 — `{ "date": "2026-12-17", "used": 3, "limit": 10 }`.
  static const String scanQuotaKey = 'scanQuota';

  /// 날짜 판단에 쓰는 시계(테스트에서 갈아끼운다).
  final DateTime Function() _clock;

  Map<String, Object?> _values = <String, Object?>{};

  /// 저장된 원문을 읽는다. 없거나 읽을 수 없으면 null.
  Future<String?> readStored();

  /// 원문을 저장한다. 실패해도 예외를 던지지 않는다.
  Future<void> writeStored(String raw);

  @override
  bool get onboardingCompleted => _values[onboardingKey] == true;

  @override
  ScanQuota get scanQuota {
    final Map<String, Object?> stored = asJsonMap(_values[scanQuotaKey]);
    // 다른 날 쓴 기록은 세지 않는다 — 매일 0회에서 다시 시작한다.
    if (asString(stored['date']) != _dayKey(_clock())) {
      return const ScanQuota();
    }
    return ScanQuota.fromJson(stored);
  }

  /// 지금 담긴 설정(진단·테스트용).
  Map<String, Object?> get values => Map<String, Object?>.unmodifiable(_values);

  @override
  Future<void> load() async {
    final String? raw = await readStored();
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      _values = asJsonMap(jsonDecode(raw));
    } on FormatException {
      // 설정이 깨졌으면 기본값으로 시작한다 — 설정은 보조 정보라 앱을 막지 않는다.
    }
  }

  @override
  Future<void> setOnboardingCompleted(bool value) async {
    _values[onboardingKey] = value;
    await _write();
  }

  @override
  Future<void> setScanQuota(ScanQuota quota) async {
    _values[scanQuotaKey] = <String, Object?>{
      'date': _dayKey(_clock()),
      ...quota.toJson(),
    };
    await _write();
  }

  /// 지금 담긴 설정을 파일에 쓴다.
  Future<void> _write() async {
    await writeStored(
      '${const JsonEncoder.withIndent('  ').convert(_values)}\n',
    );
  }
}

/// 기기 시간대 기준 날짜 키 — `2026-12-17`.
String _dayKey(DateTime now) {
  final String month = now.month.toString().padLeft(2, '0');
  final String day = now.day.toString().padLeft(2, '0');
  return '${now.year}-$month-$day';
}

/// 파일·브라우저 없이 메모리에만 두는 설정(테스트·미리보기).
class MemoryAppPrefs implements AppPrefs {
  MemoryAppPrefs({
    this.onboardingCompleted = false,
    this.scanQuota = const ScanQuota(),
  });

  @override
  bool onboardingCompleted;

  /// 오늘 쓴 스캔 횟수 — 테스트가 원하는 상태에서 시작하게 직접 넣을 수 있다.
  @override
  ScanQuota scanQuota;

  @override
  Future<void> load() async {}

  @override
  Future<void> setOnboardingCompleted(bool value) async {
    onboardingCompleted = value;
  }

  @override
  Future<void> setScanQuota(ScanQuota quota) async {
    scanQuota = quota;
  }
}
