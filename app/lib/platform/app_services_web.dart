import '../core/state/party_controller.dart';
import '../core/storage/app_prefs.dart';
import '../core/storage/draft_repository_web.dart';
import '../core/storage/party_repository_web.dart';

/// 앱 시작 묶음 — 화면이 쓰는 모임 상태와 앱 설정.
class AppServices {
  const AppServices({required this.controller, required this.prefs});

  /// 모임 목록 상태(저장소 포함).
  final PartyController controller;

  /// 앱 설정(최초 실행 가이드 완료 여부 등).
  final AppPrefs prefs;
}

/// 브라우저 `localStorage`로 앱을 준비한다.
///
/// 모임·초안·설정이 브라우저 저장소에만 남고 서버로 보내지 않는다. 저장은
/// `localStorage` 구현을 직접 쓴다 — 웹 빌드에서만 컴파일되는 파일이다.
Future<AppServices> createAppServices() async {
  final AppPrefs prefs = await createAppPrefs();
  await prefs.load();
  final PartyController controller = PartyController(
    PartyRepository(),
    drafts: DraftRepository(),
  );
  await controller.load();
  return AppServices(controller: controller, prefs: prefs);
}
