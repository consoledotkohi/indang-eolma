import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import worker, { modelCandidates } from '../src/index.ts';
import type { Env } from '../src/index.ts';
import type { KvLike } from '../src/rate_limit.ts';

/** 테스트용 KV. */
class FakeKv implements KvLike {
  readonly store = new Map<string, string>();

  async get(key: string): Promise<string | null> {
    return this.store.get(key) ?? null;
  }

  async put(key: string, value: string): Promise<void> {
    this.store.set(key, value);
  }
}

/** 테스트용 Gemini 응답. */
function geminiResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

/** Gemini가 정상 영수증을 돌려주는 꼴. */
function geminiReceipt(): unknown {
  return {
    candidates: [
      {
        content: {
          parts: [
            {
              text: JSON.stringify({
                storeName: '훠궈',
                currency: 'CNY',
                items: [
                  { name: '소고기 세트', quantity: 1, unitAmount: 58 },
                  { name: '음료', quantity: 2, unitAmount: 10 },
                ],
                totalAmount: 78,
                confidence: 0.8,
              }),
            },
          ],
        },
      },
    ],
  };
}

/** 기본 환경: 키·KV·한도 10(모델은 지정하지 않아 기본값을 쓴다). */
function makeEnv(overrides: Partial<Env> = {}): Env {
  return {
    GEMINI_API_KEY: 'test-key',
    RATE_LIMIT: new FakeKv(),
    ...overrides,
  };
}

/** `/scan` 요청 — 기본은 정상 JPEG base64. */
function scanRequest(
  body: unknown = { image: 'AAAA', mimeType: 'image/jpeg', currencyHint: 'CNY' },
  headers: Record<string, string> = {},
): Request {
  return new Request('https://proxy.example.workers.dev/scan', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'cf-connecting-ip': '203.0.113.7',
      ...headers,
    },
    body: JSON.stringify(body),
  });
}

test('모델을 지정하지 않으면 gemini-3.5-flash-lite로 부른다', async () => {
  let calledUrl = '';
  globalThis.fetch = async (input) => {
    calledUrl = String(input);
    return geminiResponse(geminiReceipt());
  };

  const response = await worker.fetch(
    scanRequest(),
    makeEnv({ GEMINI_MODEL: undefined }),
  );
  assert.equal(response.status, 200);
  assert.match(
    calledUrl,
    /models\/gemini-3\.5-flash-lite:generateContent$/,
  );
});

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

test('GET /health — 서비스·모델·키 설정 여부를 알려 준다', async () => {
  const response = await worker.fetch(
    new Request('https://proxy.example.workers.dev/health'),
    makeEnv(),
  );

  assert.equal(response.status, 200);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.ok, true);
  assert.equal(body.service, 'indang-eolma-proxy');
  assert.equal(body.model, 'gemini-3.5-flash-lite');
  assert.deepEqual(body.fallbackModels, [
    'gemini-3.1-flash-lite',
    'gemini-3.8-flash',
  ]);
  assert.equal(body.geminiKeyConfigured, true);
  assert.equal(body.dailyLimit, 10);
  assert.equal(body.rateLimitStore, 'kv');
});

test('키가 없으면 health가 그 사실을 알려 준다', async () => {
  const response = await worker.fetch(
    new Request('https://proxy.example.workers.dev/health'),
    makeEnv({ GEMINI_API_KEY: undefined }),
  );
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.geminiKeyConfigured, false);
});

test('OPTIONS는 CORS 헤더와 204로 답한다', async () => {
  const response = await worker.fetch(
    new Request('https://proxy.example.workers.dev/scan', { method: 'OPTIONS' }),
    makeEnv({ ALLOWED_ORIGIN: 'https://indang.example' }),
  );
  assert.equal(response.status, 204);
  assert.equal(
    response.headers.get('access-control-allow-origin'),
    'https://indang.example',
  );
  assert.match(
    response.headers.get('access-control-allow-headers') ?? '',
    /x-app-token/,
  );
});

test('없는 경로는 404', async () => {
  const response = await worker.fetch(
    new Request('https://proxy.example.workers.dev/nope'),
    makeEnv(),
  );
  assert.equal(response.status, 404);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'not_found');
});

test('/scan은 POST만 받는다', async () => {
  const response = await worker.fetch(
    new Request('https://proxy.example.workers.dev/scan'),
    makeEnv(),
  );
  assert.equal(response.status, 405);
});

test('앱 토큰을 설정하면 헤더가 맞아야 한다', async () => {
  globalThis.fetch = async () => geminiResponse(geminiReceipt());

  const unauthorized = await worker.fetch(
    scanRequest(),
    makeEnv({ APP_TOKEN: 'secret-token' }),
  );
  assert.equal(unauthorized.status, 401);

  const ok = await worker.fetch(
    scanRequest(undefined, { 'x-app-token': 'secret-token' }),
    makeEnv({ APP_TOKEN: 'secret-token' }),
  );
  assert.equal(ok.status, 200);
});

test('키가 설정되지 않았으면 503', async () => {
  const response = await worker.fetch(
    scanRequest(),
    makeEnv({ GEMINI_API_KEY: undefined }),
  );
  assert.equal(response.status, 503);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'not_configured');
});

test('사진이 없으면 400', async () => {
  const response = await worker.fetch(scanRequest({ currencyHint: 'CNY' }), makeEnv());
  assert.equal(response.status, 400);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'missing_image');
});

test('base64가 아니면 400', async () => {
  const response = await worker.fetch(
    scanRequest({ image: '이건 사진이 아님!!' }),
    makeEnv(),
  );
  assert.equal(response.status, 400);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'invalid_image');
});

test('JSON이 아니면 400', async () => {
  const response = await worker.fetch(
    new Request('https://proxy.example.workers.dev/scan', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: 'not-json',
    }),
    makeEnv(),
  );
  assert.equal(response.status, 400);
});

test('본문이 상한보다 크면 413', async () => {
  const response = await worker.fetch(
    scanRequest(),
    makeEnv({ MAX_BODY_BYTES: '20' }),
  );
  assert.equal(response.status, 413);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'too_large');
});

test('정상 요청은 정규화된 영수증을 돌려준다', async () => {
  let calledUrl = '';
  let calledInit: RequestInit | undefined;
  globalThis.fetch = async (input, init) => {
    calledUrl = String(input);
    calledInit = init;
    return geminiResponse(geminiReceipt());
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  assert.match(
    calledUrl,
    /models\/gemini-3\.5-flash-lite:generateContent$/,
  );

  const headers = calledInit?.headers as Record<string, string>;
  assert.equal(headers['x-goog-api-key'], 'test-key');
  const sent = JSON.parse(String(calledInit?.body)) as {
    contents: { parts: { inline_data?: { data: string; mime_type: string } }[] }[];
  };
  const image = sent.contents[0]?.parts.find((part) => part.inline_data);
  assert.equal(image?.inline_data?.data, 'AAAA');

  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.ok, true);
  assert.equal(body.storeName, '훠궈');
  assert.equal(body.currency, 'CNY');
  assert.equal(body.totalAmount, 78);
  assert.equal((body.items as unknown[]).length, 2);
  assert.equal(body.remaining, 9);
  // 남은 횟수는 본문과 헤더 두 곳에 같은 값으로 실린다.
  const rateLimit = body.rateLimit as Record<string, unknown>;
  assert.equal(rateLimit.limit, 10);
  assert.equal(rateLimit.remaining, 9);
  assert.ok(Number(rateLimit.resetSeconds) > 0);
  assert.equal(response.headers.get('x-ratelimit-limit'), '10');
  assert.equal(response.headers.get('x-ratelimit-remaining'), '9');
  assert.ok(Number(response.headers.get('x-ratelimit-reset')) > 0);
  // 사진 원문은 응답에 다시 담지 않는다.
  assert.equal(JSON.stringify(body).includes('AAAA'), false);
});

test('Gemini가 실패하면 502', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return geminiResponse({ error: 'boom' }, 500);
  };
  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  // 폴백 목록을 모두 시도한 뒤 실패로 답한다.
  assert.equal(calls, 3);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_failed');
  assert.equal(body.message, '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요');
});

test('429면 다음 폴백 모델로 다시 시도한다', async () => {
  const calledUrls: string[] = [];
  globalThis.fetch = async (input) => {
    const url = String(input);
    calledUrls.push(url);
    if (url.includes('gemini-3.5-flash-lite')) {
      return geminiResponse({ error: 'quota' }, 429);
    }
    return geminiResponse(geminiReceipt());
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 200);
  assert.equal(calledUrls.length, 2);
  assert.match(calledUrls[0] ?? '', /models\/gemini-3\.5-flash-lite:generateContent$/);
  assert.match(calledUrls[1] ?? '', /models\/gemini-3\.1-flash-lite:generateContent$/);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.ok, true);
  assert.equal(body.model, 'gemini-3.1-flash-lite');
});

test('503·500이어도 폴백을 순서대로 시도해 성공하면 200', async () => {
  const calledUrls: string[] = [];
  const statuses = [503, 500, 200];
  globalThis.fetch = async (input) => {
    const url = String(input);
    calledUrls.push(url);
    const status = statuses[calledUrls.length - 1] ?? 500;
    return status === 200
      ? geminiResponse(geminiReceipt())
      : geminiResponse({ error: 'busy' }, status);
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 200);
  assert.equal(calledUrls.length, 3);
  assert.match(calledUrls[0] ?? '', /gemini-3\.5-flash-lite/);
  assert.match(calledUrls[1] ?? '', /gemini-3\.1-flash-lite/);
  assert.match(calledUrls[2] ?? '', /gemini-3\.8-flash/);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.model, 'gemini-3.8-flash');
});

test('env.GEMINI_MODEL을 지정하면 그것을 먼저 부르고 실패하면 폴백한다', async () => {
  const calledUrls: string[] = [];
  globalThis.fetch = async (input) => {
    const url = String(input);
    calledUrls.push(url);
    if (url.includes('gemini-custom-model')) {
      return geminiResponse({ error: 'busy' }, 503);
    }
    return geminiResponse(geminiReceipt());
  };

  const response = await worker.fetch(
    scanRequest(),
    makeEnv({ GEMINI_MODEL: 'gemini-custom-model' }),
  );
  assert.equal(response.status, 200);
  assert.equal(calledUrls.length, 2);
  assert.match(calledUrls[0] ?? '', /models\/gemini-custom-model:generateContent$/);
  assert.match(calledUrls[1] ?? '', /models\/gemini-3\.5-flash-lite:generateContent$/);
});

test('400처럼 다시 시도해도 소용없는 응답은 폴백하지 않는다', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return geminiResponse({ error: 'bad request' }, 400);
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  assert.equal(calls, 1);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_failed');
  assert.equal(response.headers.get('x-gemini-status'), '400');
  assert.equal(response.headers.get('x-gemini-error'), 'gemini_invalid_request');
});

test('지역 미지원 400(FAILED_PRECONDITION)은 gemini_region_blocked로 분류해 추적한다', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return geminiResponse(
      {
        error: {
          code: 400,
          message: 'User location is not supported for the API use.',
          status: 'FAILED_PRECONDITION',
        },
      },
      400,
    );
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  // 다른 모델도 같은 거점에서 불리므로 다시 시도하지 않는다.
  assert.equal(calls, 1);
  assert.equal(response.headers.get('x-gemini-status'), '400');
  assert.equal(response.headers.get('x-gemini-error'), 'gemini_region_blocked');
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_failed');
  // 응답 본문(사진·프롬프트와 섞이는 오류 메시지)은 돌려주지 않는다.
  assert.equal(JSON.stringify(body).includes('User location'), false);
});

test('Gemini가 모든 폴백 모델에서 429면 사용자에게 429와 혼잡 안내를 준다', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return geminiResponse({ error: { code: 429, status: 'RESOURCE_EXHAUSTED' } }, 429);
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(calls, 3);
  assert.equal(response.status, 429);
  assert.equal(response.headers.get('x-gemini-status'), '429');
  assert.equal(response.headers.get('x-gemini-error'), 'gemini_rate_limited');
  // Gemini 쪽 혼잡은 사용자의 하루 한도와 다른 안내다. rateLimit을 덮어쓰지 않는다.
  assert.equal(response.headers.get('retry-after'), null);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_rate_limited');
  assert.equal(body.message, '지금 영수증 인식 요청이 많아요. 잠시 뒤 다시 시도해 주세요');
  assert.equal(body.rateLimit, undefined);
});

test('429와 5xx가 섞이면 502 gemini_failed로 답한다', async () => {
  const statuses = [429, 503, 429];
  let calls = 0;
  globalThis.fetch = async () => {
    const status = statuses[calls] ?? 500;
    calls += 1;
    return geminiResponse({ error: 'busy' }, status);
  };

  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(calls, 3);
  assert.equal(response.status, 502);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_failed');
  assert.equal(response.headers.get('x-gemini-error'), 'gemini_server_error');
});

test('image base64에 공백·줄바꿈이 섞여도 걷어 내고 Gemini로 보낸다', async () => {
  let sentImage = '';
  globalThis.fetch = async (_input, init) => {
    const sent = JSON.parse(String(init?.body)) as {
      contents: { parts: { inline_data?: { data: string } }[] }[];
    };
    sentImage =
      sent.contents[0]?.parts.find((part) => part.inline_data)?.inline_data?.data ?? '';
    return geminiResponse(geminiReceipt());
  };

  const response = await worker.fetch(
    scanRequest({ image: 'AA\nAA\r\n A A', mimeType: 'image/jpeg' }),
    makeEnv(),
  );
  assert.equal(response.status, 200);
  assert.equal(sentImage, 'AAAAAA');
});

test('공백만 남는 image는 400 invalid_image', async () => {
  const response = await worker.fetch(
    scanRequest({ image: ' \n\t ' }),
    makeEnv(),
  );
  assert.equal(response.status, 400);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'invalid_image');
});

test('Gemini에 연결하지 못하면 502 gemini_unreachable과 진단 헤더', async () => {
  globalThis.fetch = async () => {
    throw new Error('network down');
  };
  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_unreachable');
  assert.equal(response.headers.get('x-gemini-status'), 'network');
  assert.equal(response.headers.get('x-gemini-error'), 'gemini_network');
});

test('modelCandidates는 지정 모델을 먼저 두고 중복을 뺀다', () => {
  assert.deepEqual(modelCandidates(), [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-3.8-flash',
  ]);
  assert.deepEqual(modelCandidates('gemini-3.1-flash-lite'), [
    'gemini-3.1-flash-lite',
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
  ]);
  assert.deepEqual(modelCandidates('gemini-custom-model'), [
    'gemini-custom-model',
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-3.8-flash',
  ]);
});

test('Gemini에 연결하지 못하면 502 gemini_unreachable', async () => {
  globalThis.fetch = async () => {
    throw new Error('network down');
  };
  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'gemini_unreachable');
});

test('읽을 수 없는 응답이면 502 unreadable_receipt', async () => {
  globalThis.fetch = async () =>
    geminiResponse({ candidates: [{ content: { parts: [{ text: '모르겠어요' }] } }] });
  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'unreadable_receipt');
});

test('품목이 비면 502 no_items', async () => {
  globalThis.fetch = async () =>
    geminiResponse({
      candidates: [
        {
          content: {
            parts: [
              {
                text: JSON.stringify({
                  storeName: '영수증',
                  currency: 'KRW',
                  items: [],
                  totalAmount: 0,
                }),
              },
            ],
          },
        },
      ],
    });
  const response = await worker.fetch(scanRequest(), makeEnv());
  assert.equal(response.status, 502);
  const body = (await response.json()) as Record<string, unknown>;
  assert.equal(body.error, 'no_items');
});

test('하루 한도를 넘으면 429와 retry-after', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return geminiResponse(geminiReceipt());
  };

  const env = makeEnv({ RATE_LIMIT_PER_DAY: '1' });
  const first = await worker.fetch(scanRequest(), env);
  assert.equal(first.status, 200);

  const second = await worker.fetch(scanRequest(), env);
  assert.equal(second.status, 429);
  assert.ok(Number(second.headers.get('retry-after')) > 0);
  // 한도 정보는 본문과 헤더에 함께 실린다.
  assert.equal(second.headers.get('x-ratelimit-limit'), '1');
  assert.equal(second.headers.get('x-ratelimit-remaining'), '0');
  assert.ok(Number(second.headers.get('x-ratelimit-reset')) > 0);
  const body = (await second.json()) as Record<string, unknown>;
  assert.equal(body.error, 'rate_limited');
  const rateLimit = body.rateLimit as Record<string, unknown>;
  assert.equal(rateLimit.limit, 1);
  assert.equal(rateLimit.remaining, 0);
  assert.ok(Number(rateLimit.resetSeconds) > 0);
  // 두 번째는 Gemini를 부르지 않는다.
  assert.equal(calls, 1);
});

test('CORS는 앱이 남은 횟수·진단 헤더를 읽을 수 있게 노출한다', async () => {
  globalThis.fetch = async () => geminiResponse(geminiReceipt());
  const response = await worker.fetch(scanRequest(), makeEnv());

  const exposed = (
    response.headers.get('access-control-expose-headers') ?? ''
  ).toLowerCase();
  for (const header of [
    'x-ratelimit-limit',
    'x-ratelimit-remaining',
    'x-ratelimit-reset',
    'x-gemini-status',
    'x-gemini-error',
  ]) {
    assert.ok(exposed.includes(header), `expose ${header}`);
  }
});

test('KV가 없으면 워커 메모리에만 세도 동작한다', async () => {
  globalThis.fetch = async () => geminiResponse(geminiReceipt());
  const env = makeEnv({ RATE_LIMIT: undefined, RATE_LIMIT_PER_DAY: '1' });

  const first = await worker.fetch(scanRequest(), env);
  assert.equal(first.status, 200);
  const second = await worker.fetch(scanRequest(), env);
  assert.equal(second.status, 429);
});
