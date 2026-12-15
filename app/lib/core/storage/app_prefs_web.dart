import 'app_prefs.dart';
import 'local_storage_document.dart';

/// 웹 설정 저장소 — `localStorage`의 `indang_eolma.settings` 칸 하나.
///
/// 모바일 `settings.json`과 같은 JSON 포맷을 그대로 쓴다. 웹 빌드에서만 컴파일된다
/// (`app_prefs.dart`의 조건부 import).
Future<AppPrefs> createAppPrefs() async => WebAppPrefs();

/// `localStorage`에 설정을 담는다.
class WebAppPrefs extends JsonAppPrefs {
  WebAppPrefs({LocalStorageDocument? document})
    : document =
          document ?? const LocalStorageDocument('indang_eolma.settings');

  /// 저장 칸.
  final LocalStorageDocument document;

  @override
  Future<String?> readStored() => document.read();

  @override
  Future<void> writeStored(String raw) async {
    await document.write(raw);
  }
}
