// 브리지 JS만 다시 묶는다: `npm run build:bridge`
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { bundleBridge } from './bundle-bridge.mjs';

const tossDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const outfile = await bundleBridge(tossDir);
console.log(`bridge → ${path.relative(tossDir, outfile)}`);
