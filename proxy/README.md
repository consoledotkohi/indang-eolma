# proxy — 인당얼마 영수증 파싱 프록시 (Cloudflare Workers)

Gemini API 키를 앱 밖에 두기 위한 얇은 프록시입니다. 앱은 영수증 사진(EXIF 제거된 JPEG)을
base64로 보내고, 워커가 Gemini Vision으로 읽어 **품목·합계·통화**로 정규화해 돌려줍니다.

## 원칙 (기획서 v1.1)

- **키는 서버에만.** 앱은 Gemini 키를 갖지 않고 이 워커만 갖습니다(`wrangler secret`).
- **무저장.** 사진과 응답은 요청 처리 중 메모리에만 있고, 로그·DB·캐시에 남기지 않습니다.
  (`cache-control: no-store`, 응답에 사진을 되돌려 담지 않음)
  저장하는 것은 하루 한도 카운터(`날짜:IP해시 → 횟수`)뿐입니다.
- **EXIF 제거는 앱에서.** 위치·기기 메타데이터는 앱이 보내기 전에 지웁니다
  (`app/lib/core/scan/jpeg_exif.dart`). 워커는 그 결과만 받습니다.
- **요청 제한.** IP당 하루 10회(기본값, `RATE_LIMIT_PER_DAY`로 조정), 본문 5MB 상한,
  선택적으로 앱 토큰(`x-app-token`). 남은 횟수는 응답 본문의 `rateLimit`과
  `x-ratelimit-*` 헤더에 함께 실립니다.
- **통화 3모드.** 앱은 KRW 기준 금액만 저장하고, 응답에는 통화 코드와 원본 금액을 함께 담습니다.

## 구조

```
proxy/
├── src/index.ts        # 워커 진입점 — 라우팅 · 토큰 · 크기 제한 · 한도 · Gemini 호출
├── src/receipt.ts      # 응답 정규화 · 프롬프트 · Gemini 요청 본문 (순수 함수)
├── src/rate_limit.ts   # 하루 한도 (KV / 메모리) · IP 해시
├── test/*.test.ts      # node --test (외부 네트워크 없음 — fetch를 가짜로 바꿈)
├── wrangler.toml       # 워커 설정 · 환경 변수
├── .dev.vars.example   # 로컬 개발용 비밀값 예시 (실제 .dev.vars 는 커밋 금지)
└── package.json
```

## API

### `GET /health`

```json
{ "ok": true, "service": "indang-eolma-proxy", "model": "gemini-3.5-flash-lite",
  "fallbackModels": ["gemini-3.1-flash-lite", "gemini-3.8-flash"],
  "geminiKeyConfigured": true, "dailyLimit": 10, "rateLimitStore": "kv",
  "colo": "ICN" }
```

`colo`는 요청이 들어온 Cloudflare 거점입니다. 워커가 실제로 돈 거점은 응답 헤더 `cf-placement`로
확인합니다(Placement Hint가 적용되면 `remote-ICN`처럼 보입니다).

모델은 `GEMINI_MODEL` 환경변수로 바꿉니다(기본 `gemini-3.5-flash-lite`: 뉴질랜드·일본 영수증을
100% 인식하며 실측 약 2초). Gemini가 `429`(한도 초과)나 `5xx`(과부하)로 실패하면 바로 `502`로
끝내지 않고 **폴백 모델을 순서대로 다시 시도**합니다: `gemini-3.5-flash-lite` →
`gemini-3.1-flash-lite` → `gemini-3.8-flash`. `GEMINI_MODEL`을 지정하면 그 모델이 맨 앞에
오고, 이어서 같은 폴백 목록을 시도합니다. `400`처럼 다시 시도해도 소용없는 응답은 바로 실패합니다.
(`gemini-2.5-flash-lite`는 신규 API 키에서 404 `no longer available to new users`가 나므로 쓰지 않습니다.)

**지역 고정(Placement Hints).** Gemini API는 요청을 보낸 Cloudflare 거점의 출구 IP로 지역을 판단합니다.
한국 사용자의 요청이 HKG(홍콩) 거점에서 처리되면 Gemini가 `400 FAILED_PRECONDITION`
(`User location is not supported for the API use.`)로 거절해 영수증 스캔이 502로 실패했습니다(2026-12-18 실측).
그래서 `wrangler.toml`의 `[placement] region = "gcp:asia-northeast3"`로 워커가 GCP 서울 리전에
가까운 거점에서 돌게 고정했습니다. 이 키는 wrangler v4 이상이 읽습니다.

Gemini가 폴백 모델 전부에서 `429`를 돌려주면 사용자 하루 한도와 다른 문제이므로
`429 gemini_rate_limited`(`지금 영수증 인식 요청이 많아요. 잠시 뒤 다시 시도해 주세요`)로 답합니다.

### `POST /scan`

요청:

```json
{ "image": "<base64 JPEG>", "mimeType": "image/jpeg", "currencyHint": "CNY" }
```

`image` base64에 줄바꿈·공백이 섞여 있어도 걷어 내고 받습니다(iOS WebView·브리지가 줄을 나눠 보내는 경우).

성공 `200`:

```json
{ "ok": true, "storeName": "훠궈", "currency": "CNY",
  "items": [ { "name": "소고기 세트", "quantity": 1, "unitAmount": 58 } ],
  "totalAmount": 100, "confidence": 0.82, "model": "gemini-3.5-flash-lite", "remaining": 9,
  "rateLimit": { "limit": 10, "remaining": 9, "resetSeconds": 43200 } }
```

성공·한도 초과 응답에는 같은 값을 HTTP 헤더로도 담습니다 — 앱이 오늘 남은 횟수를 배지로
보여 주는 데 씁니다.

| 헤더 | 뜻 |
|---|---|
| `x-ratelimit-limit` | 하루 한도(10) |
| `x-ratelimit-remaining` | 오늘 남은 횟수 |
| `x-ratelimit-reset` | 한도 초기화까지 남은 초 |
| `retry-after` | 한도 초과(429) 때 같은 값 |
| `x-gemini-status` | Gemini 응답 HTTP 상태(연결 실패면 `network`) |
| `x-gemini-error` | Gemini 실패 분류: `gemini_region_blocked` · `gemini_invalid_request` · `gemini_auth` · `gemini_rate_limited` · `gemini_server_error` · `gemini_network` · `gemini_unreadable_response` |

웹 빌드는 이 헤더를 읽으려면 CORS 노출 목록에 있어야 하므로,
`access-control-expose-headers`에 위 이름을 모두 넣어 두었습니다.
진단 헤더·로그에는 상태 코드와 분류만 남기고 사진·프롬프트·Gemini 응답 본문은 남기지 않습니다.

- `totalAmount`가 품목 합보다 크면(부가세·봉사료) 차액을 `세금 · 봉사료` 줄로 넣어 합계를 맞춥니다.
- `totalAmount`가 품목 합보다 작으면 OCR 오류로 보고 품목 합을 씁니다.
- 품목은 최대 40개, 이름은 60자까지 자릅니다.

실패 응답은 모두 `{ "ok": false, "error": "<코드>", "message": "<앱이 그대로 보여 줄 문구>" }` 입니다.

| 상태 | `error` | 뜻 |
|---|---|---|
| 400 | `invalid_request` / `missing_image` / `invalid_image` | 본문·사진 형식 문제 |
| 401 | `unauthorized` | `APP_TOKEN`을 설정한 경우 토큰 불일치 |
| 413 | `too_large` | 본문이 `MAX_BODY_BYTES` 초과 |
| 429 | `rate_limited` | IP당 하루 한도 초과 (`retry-after` 초, `rateLimit` 포함) |
| 429 | `gemini_rate_limited` | Gemini 쪽 한도 초과가 폴백 모델 전부에서 났을 때(사용자 하루 한도와 별개, `rateLimit` 없음) |
| 502 | `gemini_failed` / `gemini_unreachable` / `unreadable_receipt` / `no_items` | 인식 실패 (`x-gemini-status`·`x-gemini-error` 진단 헤더 동반) |
| 503 | `not_configured` | `GEMINI_API_KEY` 미설정 |

## 실행

```bash
npm install
cp .dev.vars.example .dev.vars   # GEMINI_API_KEY (선택: APP_TOKEN) 채우기
npm run dev                      # http://localhost:8787/health
npm run test                     # node --test (외부 네트워크 없이 54개)
npm run typecheck                # tsc --noEmit
npm run check                    # typecheck + test
npm run deploy                   # wrangler deploy
```

배포 시에는 `wrangler secret put GEMINI_API_KEY` 로 키를 넣습니다. `wrangler.toml` 의
`[vars]` 에 키를 적지 않습니다. 앱과 토큰을 공유하려면 `wrangler secret put APP_TOKEN`
후 앱을 `--dart-define=RECEIPT_APP_TOKEN=...` 로 빌드합니다.

하루 한도를 인스턴스 재시작 뒤에도 유지하려면 KV를 붙입니다.

```bash
wrangler kv namespace create RATE_LIMIT
# 출력된 id를 wrangler.toml 의 [[kv_namespaces]] 주석에 채운다
```

## 앱 쪽 연결

- 클라이언트: `app/lib/core/scan/receipt_proxy_client.dart` (`ReceiptProxyClient`)
- 빌드: `flutter run --dart-define=RECEIPT_PROXY_URL=https://<worker>.workers.dev`
- 주소가 없거나 `demoMode`면 앱은 시안용 샘플 영수증(`scan_presets.dart`)으로 검수 화면을 띄웁니다.

## 테스트

`npm run test` 는 Node 22.6+ 의 타입 스트리핑(`--experimental-strip-types`)으로 `.ts`를 바로
실행합니다. 외부 네트워크를 쓰지 않습니다 — Gemini 호출은 `globalThis.fetch`를 가짜로 바꿔
검증하고, KV는 메모리 구현으로 대신합니다.

- `test/receipt.test.ts` — JSON 추출, 정규화(통화·수량·세금 줄·상한), 프롬프트·요청 본문
- `test/rate_limit.test.ts` — 날짜 키·IP 해시·메모리/KV 카운터
- `test/worker.test.ts`: 라우팅·토큰·크기·한도·Gemini 실패·폴백 재시도·정상 응답
