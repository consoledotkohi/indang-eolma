/// 모임 목록 로컬 저장소 — 화면이 쓰는 입구.
///
/// 같은 `PartyRepository`를 모바일·데스크톱은 `parties.json` 파일로
/// (`party_repository_io.dart`), 웹은 `localStorage`로(`party_repository_web.dart`)
/// 구현한다. 웹 빌드에 `dart:io`가 섞이지 않도록 조건부 import로 한쪽만 컴파일한다.
library;

export 'party_repository_io.dart'
    if (dart.library.js_interop) 'party_repository_web.dart';
