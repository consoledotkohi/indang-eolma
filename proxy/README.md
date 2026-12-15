# proxy — 인당얼마 영수증 파싱 프록시 (Cloudflare Workers)

Gemini API 키를 앱 밖에 두기 위한 얇은 프록시입니다. 실제 영수증 파싱 엔드포인트는 **Commit 5** 에서 붙이고, 지금은 헬스체크만 있는 뼈대입니다.

## 원칙 (기획서 v1.1)

- **키는 서버에만.** 앱은 Gemini 키를 갖지 않고 이 워커만 갖습니다.
- **무저장.** 이미지와 응답은 요청 처리 중에만 메모리에 있고, 로그·DB에 남기지 않습니다.
- **EXIF 제거는 앱에서.** 위치·기기 메타데이터는 앱이 전송 전에 지우고 1,600px로 압축해 올립니다. 워커는 그 결과만 받습니다.
- **요청 제한.** 기기·계정 단위로 1일 10회(IP 기준) — 무료 한도(10M req/월) 보호와 남용 방지.
- **통화 3모드.** 앱은 KRW 기준 금액만 저장하고, 응답에는 통화 코드와 원본 금액을 함께 담습니다.

## 구조

```
proxy/
├── src/index.ts        # 워커 진입점 (지금은 /health 만)
├── wrangler.toml       # 워커 설정 · 환경 변수 매핑
├── .dev.vars.example   # 로컬 개발용 비밀값 예시 (실제 .dev.vars 는 커밋 금지)
└── package.json
```

## 실행

```bash
npm install
cp .dev.vars.example .dev.vars   # GEMINI_API_KEY 채우기
npm run dev                      # http://localhost:8787/health
npm run typecheck                # tsc --noEmit
npm run deploy                   # wrangler deploy
```

배포 시에는 `wrangler secret put GEMINI_API_KEY` 로 키를 넣습니다. `wrangler.toml` 의 `[vars]` 에 키를 적지 않습니다.

## 예정 API (Commit 5)

| 메서드 | 경로 | 요청 | 응답 |
|---|---|---|---|
| `POST` | `/scan` | EXIF 제거된 JPEG(1,600px), 통화 힌트 | `{ merchant, date, currency, items: [{ name, qty, unitAmount }], total, confidence }` |
| `GET` | `/health` | — | `{ ok, service, model }` |

응답에 실패한 품목이 있으면 앱에서 **확인 · 인식 결과 수정** 화면으로 넘깁니다. 신뢰도가 낮은 항목만 다시 찍게 안내합니다.
