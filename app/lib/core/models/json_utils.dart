/// JSON 직렬화 보조 함수.
///
/// 로컬 저장(Isar/SQLite)·백업 파일 모두를 염두에 두고, `num`·`String`·`null`이
/// 섞여 들어와도 같은 값으로 읽히도록 방어적으로 파싱한다. 모델의 `fromJson`은
/// 여기 있는 함수만 거치므로, 저장 포맷이 조금 달라져도 모델 코드는 그대로 쓸 수 있다.
library;

/// 정수를 읽는다. (`4`, `4.0`, `"4"` 모두 4)
int? asIntOrNull(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

/// 정수를 읽고, 값이 없으면 [fallback]을 쓴다.
int asInt(Object? value, {int fallback = 0}) => asIntOrNull(value) ?? fallback;

/// 실수를 읽는다. (`195`, `195.5`, `"195.5"` 모두 195.0 / 195.5)
double? asDoubleOrNull(Object? value) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim());
  }
  return null;
}

/// 실수를 읽고, 값이 없으면 [fallback]을 쓴다.
double asDouble(Object? value, {double fallback = 0}) =>
    asDoubleOrNull(value) ?? fallback;

/// 문자열을 읽는다.
String asString(Object? value, {String fallback = ''}) {
  if (value is String) {
    return value;
  }
  if (value == null) {
    return fallback;
  }
  return '$value';
}

/// 논리값을 읽는다.
bool asBool(Object? value, {bool fallback = false}) =>
    value is bool ? value : fallback;

/// 날짜를 읽는다. 저장 포맷은 ISO-8601 문자열(`toIso8601String()`)이다.
DateTime? asDateTimeOrNull(Object? value) {
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

/// 날짜를 저장 포맷(ISO-8601 문자열)으로 바꾼다.
String? dateTimeToJson(DateTime? value) => value?.toIso8601String();

/// 문자열 목록을 읽는다. 문자열이 아닌 원소는 버린다.
List<String> asStringList(Object? value) {
  if (value is List) {
    final List<String> out = <String>[];
    for (final Object? item in value) {
      if (item is String) {
        out.add(item);
      }
    }
    return out;
  }
  return const <String>[];
}

/// JSON 객체를 읽는다.
Map<String, Object?> asJsonMap(Object? value) {
  if (value is Map) {
    final Map<String, Object?> out = <String, Object?>{};
    for (final MapEntry<Object?, Object?> entry in value.entries) {
      final Object? key = entry.key;
      if (key is String) {
        out[key] = entry.value;
      }
    }
    return out;
  }
  return const <String, Object?>{};
}

/// JSON 객체 목록을 읽는다.
List<Map<String, Object?>> asJsonMapList(Object? value) {
  if (value is List) {
    final List<Map<String, Object?>> out = <Map<String, Object?>>[];
    for (final Object? item in value) {
      if (item is Map) {
        out.add(asJsonMap(item));
      }
    }
    return out;
  }
  return const <Map<String, Object?>>[];
}
