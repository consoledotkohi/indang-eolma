import 'package:web/web.dart' as web;

/// 브라우저 `localStorage` 한 칸 — 웹에서 `dart:io` 파일 대신 쓰는 저장 수단.
///
/// 모바일의 `parties.json`·`drafts.json`·`settings.json`과 같은 JSON 원문을 그대로
/// 넣는다. 저장 칸 이름만 다르다.
class LocalStorageDocument {
  const LocalStorageDocument(this.key);

  /// 저장 칸 이름(`indang_eolma.parties` 등).
  final String key;

  /// 원문을 읽는다. 칸이 없거나 읽을 수 없으면 null.
  Future<String?> read() async {
    try {
      return web.window.localStorage.getItem(key);
    } on Object {
      return null;
    }
  }

  /// 원문을 쓴다. 저장했으면 true — 용량 초과·사생활 보호 모드에서는 false.
  Future<bool> write(String raw) async {
    try {
      web.window.localStorage.setItem(key, raw);
    } on Object {
      return false;
    }
    return true;
  }

  /// 깨진 원문을 `{key}.broken` 칸에 남긴다(원본 보존).
  Future<void> preserveBroken() async {
    try {
      final String? raw = web.window.localStorage.getItem(key);
      if (raw != null) {
        web.window.localStorage.setItem('$key.broken', raw);
      }
    } on Object {
      // 백업까지 실패하면 원본을 그대로 두고 진행한다.
    }
  }
}
