import { defineConfig } from '@apps-in-toss/web-framework/config';

/**
 * 인당얼마 — 앱인토스 WebView 미니앱 설정 (SDK 3.x).
 *
 * SDK 3.x부터 설정 파일 이름이 `granite.config.ts` → `apps-in-toss.config.ts`로 바뀌었고
 * `web`·`brand.displayName`·`brand.icon`은 콘솔/`package.json`으로 옮겨졌다.
 * `ait build`는 `webBundleDir`(여기서는 `dist/`)을 그대로 묶어 `<appName>.ait`를 만든다.
 *
 * `appName`은 앱인토스 콘솔에 등록한 앱 이름과 같아야 한다. 콘솔 등록 전에는 임시 이름을
 * 쓰고, 실제 이름이 정해지면 `AIT_APP_NAME` 환경 변수로 넘긴다.
 */
const appName = process.env.AIT_APP_NAME?.trim() || 'indang-eolma';

export default defineConfig({
  appName,
  webView: {
    // 앱이 자체 스크롤·뒤로가기 UI를 갖고 있어 WebView 기본 제스처를 끈다.
    pullToRefreshEnabled: false,
    allowsBackForwardNavigationGestures: false,
    overScrollMode: 'never',
    bounces: false,
  },
  navigationBar: {
    // 화면마다 앱 안에 자체 상단 바·뒤로가기 버튼이 있어 토스 뒤로가기와 겹치지 않게 끈다.
    withBackButton: false,
    withHomeButton: false,
    withTitle: true,
    theme: 'light',
  },
  permissions: [
    // 정산 문구·계좌번호 복사 / 메모 붙여넣기: JS 브리지의 Clipboard.setText·getText가 쓴다.
    { name: 'clipboard', access: 'read' },
    { name: 'clipboard', access: 'write' },
    // 영수증 촬영(openCamera)·앨범 사진 고르기(fetchAlbumPhotos).
    { name: 'camera', access: 'access' },
    { name: 'photos', access: 'read' },
  ],
  webBundleDir: 'dist',
});
