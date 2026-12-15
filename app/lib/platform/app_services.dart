/// 앱 시작에 필요한 저장소 묶음 — 플랫폼에 맞는 구현을 조건부 import로 고른다.
///
/// 모바일·데스크톱은 앱 Documents 폴더의 JSON 파일(`app_services_io.dart`),
/// 웹은 `localStorage`(`app_services_web.dart`)를 쓴다.
library;

export 'app_services_io.dart'
    if (dart.library.js_interop) 'app_services_web.dart';
