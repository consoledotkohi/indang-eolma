import 'dart:io';

import '../core/state/party_controller.dart';
import '../core/storage/app_prefs.dart';
import '../core/storage/draft_repository.dart';
import '../core/storage/party_repository.dart';
import '../core/storage/storage_directory_io.dart';

/// 앱 시작 묶음 — 화면이 쓰는 모임 상태와 앱 설정.
class AppServices {
  const AppServices({required this.controller, required this.prefs});

  /// 모임 목록 상태(저장소 포함).
  final PartyController controller;

  /// 앱 설정(최초 실행 가이드 완료 여부 등).
  final AppPrefs prefs;
}

/// 앱 Documents 폴더의 JSON 파일로 앱을 준비한다.
///
/// 모임·초안·설정이 모두 기기 안 폴더(`Documents/indang_eolma/`)에만 남는다.
Future<AppServices> createAppServices() async {
  final Directory directory = await resolveStorageDirectory();
  final AppPrefs prefs = await createAppPrefs();
  await prefs.load();
  final PartyController controller = PartyController(
    PartyRepository(file: File('${directory.path}/parties.json')),
    drafts: DraftRepository(file: File('${directory.path}/drafts.json')),
  );
  await controller.load();
  return AppServices(controller: controller, prefs: prefs);
}
