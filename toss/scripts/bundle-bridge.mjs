// `src/bridge.ts`를 브라우저에서 바로 실행하는 IIFE 번들(`toss_bridge.js`)로 묶는다.
// `window.IndangTossBridge` 전역 하나만 노출한다.
import { build } from 'esbuild';
import { mkdir } from 'node:fs/promises';
import path from 'node:path';

export async function bundleBridge(tossDir) {
  const generatedDir = path.join(tossDir, '.generated');
  await mkdir(generatedDir, { recursive: true });
  const outfile = path.join(generatedDir, 'toss_bridge.js');
  await build({
    entryPoints: [path.join(tossDir, 'src/bridge.ts')],
    bundle: true,
    format: 'iife',
    platform: 'browser',
    target: ['es2020'],
    minify: true,
    legalComments: 'none',
    sourcemap: false,
    outfile,
    logLevel: 'info',
  });
  return outfile;
}
