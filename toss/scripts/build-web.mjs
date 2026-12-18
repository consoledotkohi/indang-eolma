// 토스(.ait)용 Flutter 웹 번들을 만든다:
//   1) `src/bridge.ts` → `.generated/toss_bridge.js`
//   2) `flutter build web --release --dart-define=PLATFORM=toss ...`
//   3) Flutter 산출물을 `dist/`로 복사하고 `toss_bridge.js`를 붙여 `index.html`에 스크립트 태그 삽입
// 그 다음 `npm run build`의 `ait build`가 `dist/`를 묶어 `<appName>.ait`를 만든다.
//
// 환경 변수:
//   TOSS_AD_GROUP_ID  배너 광고 그룹 ID (없으면 공식 테스트 ID `ait-ad-test-banner-id`)
//   RECEIPT_PROXY_URL / RECEIPT_APP_TOKEN  영수증 스캔 프록시 (선택)
//   FLUTTER_BIN       flutter 실행 파일 경로 (기본 `flutter`)
import { execFileSync } from 'node:child_process';
import { cp, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { bundleBridge } from './bundle-bridge.mjs';

const tossDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const repoDir = path.resolve(tossDir, '..');
const appDir = path.join(repoDir, 'app');
const distDir = path.join(tossDir, 'dist');

const adGroupId = process.env.TOSS_AD_GROUP_ID?.trim() || 'ait-ad-test-banner-id';
const defines = ['PLATFORM=toss', `TOSS_AD_GROUP_ID=${adGroupId}`];
if (process.env.RECEIPT_PROXY_URL?.trim()) {
  defines.push(`RECEIPT_PROXY_URL=${process.env.RECEIPT_PROXY_URL.trim()}`);
}
if (process.env.RECEIPT_APP_TOKEN?.trim()) {
  defines.push(`RECEIPT_APP_TOKEN=${process.env.RECEIPT_APP_TOKEN.trim()}`);
}

// 1) 브리지 번들
const bridgeFile = await bundleBridge(tossDir);

// 2) Flutter 웹 빌드 (PLATFORM=toss)
const flutter = process.env.FLUTTER_BIN || 'flutter';
// --no-wasm-dry-run: JS(CanvasKit)만 빌드하므로 wasm 드라이 런을 건너뛰어 빌드를 빠르게 한다.
const flutterArgs = ['build', 'web', '--release', '--no-wasm-dry-run', '--base-href', '/'];
for (const define of defines) {
  flutterArgs.push(`--dart-define=${define}`);
}
console.log(`> ${flutter} ${flutterArgs.join(' ')}`);
execFileSync(flutter, flutterArgs, { cwd: appDir, stdio: 'inherit' });

// 3) dist 조립 — Flutter 산출물 + 브리지 + index.html 스크립트 태그
await rm(distDir, { recursive: true, force: true });
await mkdir(distDir, { recursive: true });
await cp(path.join(appDir, 'build', 'web'), distDir, { recursive: true });
await cp(bridgeFile, path.join(distDir, 'toss_bridge.js'));

const indexFile = path.join(distDir, 'index.html');
let html = await readFile(indexFile, 'utf8');
const scriptTag = '<script src="toss_bridge.js"></script>';
if (!html.includes(scriptTag)) {
  if (!html.includes('</head>')) {
    throw new Error('dist/index.html에 </head>가 없어 toss_bridge.js를 넣지 못했어요');
  }
  // Flutter 부트스트랩보다 먼저 `window.IndangTossBridge`가 준비되도록 head 끝에 둔다.
  html = html.replace('</head>', `  ${scriptTag}\n</head>`);
  await writeFile(indexFile, html, 'utf8');
}

console.log(`dist → ${path.relative(tossDir, distDir)} (adGroupId=${adGroupId})`);
