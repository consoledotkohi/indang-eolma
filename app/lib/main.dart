import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'core/state/party_controller.dart';
import 'core/state/party_scope.dart';
import 'core/storage/draft_repository.dart';
import 'core/storage/party_repository.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final Directory directory = await _storageDirectory();
  final PartyController controller = PartyController(
    PartyRepository(file: File('${directory.path}/parties.json')),
    drafts: DraftRepository(file: File('${directory.path}/drafts.json')),
  );
  await controller.load();
  runApp(IndangEolmaApp(controller: controller));
}

/// 모임·초안 JSON을 둘 폴더 — 앱 Documents 폴더 안 `indang_eolma/`.
///
/// 경로를 못 얻는 환경(플러그인이 없는 데스크톱 러너 등)에서는 임시 폴더로 물러난다.
/// 어느 쪽이든 기기 밖으로 나가지 않는다.
Future<Directory> _storageDirectory() async {
  try {
    final Directory documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}/indang_eolma');
  } on Exception {
    return Directory('${Directory.systemTemp.path}/indang_eolma');
  }
}

/// 인당얼마 — 총무 모임 정산·더치페이.
class IndangEolmaApp extends StatelessWidget {
  const IndangEolmaApp({super.key, required this.controller});

  /// 모임 목록 상태(저장소 포함).
  final PartyController controller;

  @override
  Widget build(BuildContext context) {
    return PartyScope(
      controller: controller,
      child: MaterialApp(
        title: '인당얼마',
        debugShowCheckedModeBanner: false,
        // 기획서 v1.1: 라이트 모드 고정. 기기 다크 모드 설정을 따르지 않는다.
        theme: AppTheme.light,
        themeMode: ThemeMode.light,
        home: const HomeScreen(),
      ),
    );
  }
}
