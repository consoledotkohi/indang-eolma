/**
 * 인당얼마 — 영수증 파싱 프록시 (Cloudflare Workers).
 *
 * 앱은 Gemini 키를 갖지 않는다. 이 워커가 키를 들고 Gemini Vision을 부르고,
 * 결과를 앱이 쓰는 모양(`storeName` · `currency` · `items` · `totalAmount`)으로
 * 정규화해 돌려준다.
 *
 * 원칙 (기획서 v1.1):
 * - **키는 서버에만.** `wrangler secret put GEMINI_API_KEY`.
 * - **무저장.** 사진·응답은 요청 처리 중 메모리에만 있고 로그·DB에 남기지 않는다.
 *   저장하는 것은 `날짜:IP해시 → 호출 횟수`뿐이다.
 * - **EXIF 제거는 앱에서.** 워커는 앱이 이미 지운 JPEG만 받는다.
 * - **요청 제한.** IP당 하루 10회(환경변수로 조정), 본문 5MB 상한.
 */

import {
  buildGeminiRequest,
  parseGeminiResponse,
  ReceiptParseError,
  type NormalizedReceipt,
} from './receipt.ts';
import {
  hashIp,
  KvRateLimiter,
  MemoryRateLimiter,
  type KvLike,
  type RateLimitDecision,
  type RateLimiter,
} from './rate_limit.ts';

export interface Env {
  /** `wrangler secret put GEMINI_API_KEY` 로 넣는다. 코드·설정에 적지 않는다. */
  GEMINI_API_KEY?: string;
  /** 먼저 시도할 모델(기본 `gemini-3.5-flash-lite`). 실패하면 폴백 목록을 차례로 시도한다. */
  GEMINI_MODEL?: string;
  /** 앱과 공유하는 토큰. 넣으면 `x-app-token` 헤더가 맞아야 호출된다. */
  APP_TOKEN?: string;
  /** IP당 하루 호출 한도(기본 10). */
  RATE_LIMIT_PER_DAY?: string;
  /** 본문 최대 바이트(기본 5MB). */
  MAX_BODY_BYTES?: string;
  /** CORS 허용 origin(기본 `*` — 모바일 앱은 CORS를 쓰지 않는다). */
  ALLOWED_ORIGIN?: string;
  /** 하루 한도 저장용 KV(없으면 워커 메모리에만 센다). */
  RATE_LIMIT?: KvLike;
}

const SERVICE = 'indang-eolma-proxy';
const DEFAULT_MODEL = 'gemini-3.5-flash-lite';
/** Gemini가 한도 초과·과부하로 실패할 때 순서대로 다시 시도할 모델. */
const FALLBACK_MODELS = [
  'gemini-3.5-flash-lite',
  'gemini-3.1-flash-lite',
  'gemini-3.8-flash',
] as const;
const DEFAULT_DAILY_LIMIT = 10;
const DEFAULT_MAX_BODY_BYTES = 5 * 1024 * 1024;

/** 허용하는 이미지 형식 — 앱은 JPEG만 보낸다(EXIF 제거 후). */
const ALLOWED_MIME = new Set(['image/jpeg', 'image/png', 'image/webp']);

/** base64 본문인지 — 공백·줄바꿈이 섞여도 받는다. */
const BASE64 = /^[A-Za-z0-9+/=\s]+$/;

/** 워커 인스턴스 안에서만 유지되는 한도 저장소(환경변수 한도별). */
const memoryLimiters = new Map<number, RateLimiter>();

function corsHeaders(env: Env): Record<string, string> {
  return {
    'access-control-allow-origin': env.ALLOWED_ORIGIN ?? '*',
    'access-control-allow-methods': 'GET,POST,OPTIONS',
    'access-control-allow-headers': 'content-type,x-app-token',
    // 웹 빌드가 남은 횟수 헤더를 읽으려면 노출 목록에 있어야 한다.
    'access-control-expose-headers': RATE_LIMIT_HEADERS.join(','),
    'access-control-max-age': '86400',
  };
}

/** 한도 정보를 담는 응답 헤더 이름 — 앱이 본문 없이도 읽을 수 있게 함께 내려준다. */
const RATE_LIMIT_HEADERS = [
  'x-ratelimit-limit',
  'x-ratelimit-remaining',
  'x-ratelimit-reset',
  'retry-after',
] as const;

/** 응답 본문의 `rateLimit` — 앱이 오늘 남은 횟수를 배지로 보여 준다. */
interface RateLimitInfo {
  /** 하루 한도. */
  limit: number;
  /** 오늘 남은 횟수. */
  remaining: number;
  /** 한도가 초기화되기까지 남은 초. */
  resetSeconds: number;
}

function rateLimitInfo(decision: RateLimitDecision): RateLimitInfo {
  return {
    limit: decision.limit,
    remaining: decision.remaining,
    resetSeconds: decision.resetSeconds,
  };
}

function rateLimitHeaders(
  decision: RateLimitDecision,
): Record<string, string> {
  return {
    'x-ratelimit-limit': String(decision.limit),
    'x-ratelimit-remaining': String(decision.remaining),
    'x-ratelimit-reset': String(decision.resetSeconds),
  };
}

function json(
  env: Env,
  body: unknown,
  status = 200,
  extra: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      ...corsHeaders(env),
      ...extra,
    },
  });
}

function failure(
  env: Env,
  status: number,
  error: string,
  message: string,
  options: {
    headers?: Record<string, string>;
    /** 한도에 걸린 응답이면 오늘 남은 횟수를 본문에도 담는다. */
    rateLimit?: RateLimitDecision;
  } = {},
): Response {
  return json(
    env,
    {
      ok: false,
      error,
      message,
      ...(options.rateLimit ? { rateLimit: rateLimitInfo(options.rateLimit) } : {}),
    },
    status,
    options.headers ?? {},
  );
}

/** 이번 요청에서 시도할 모델 목록: 지정 모델(또는 기본 모델) 먼저, 그 뒤 폴백 모델. */
export function modelCandidates(configured?: string): string[] {
  const primary = configured?.trim() || DEFAULT_MODEL;
  const list = [primary, ...FALLBACK_MODELS];
  return list.filter((model, index) => list.indexOf(model) === index);
}

/** 다른 모델로 다시 시도할 만한 응답인지: 한도 초과(429)와 서버 오류(5xx). */
function isRetryableStatus(status: number): boolean {
  return status === 429 || status >= 500;
}

/** 환경변수 숫자 읽기: 잘못 적혀 있으면 기본값. */
function readPositiveInt(value: string | undefined, fallback: number): number {
  if (!value) {
    return fallback;
  }
  const parsed = Number.parseInt(value, 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

function limiterFor(env: Env, limit: number): RateLimiter {
  const now = (): Date => new Date();
  if (env.RATE_LIMIT) {
    return new KvRateLimiter(env.RATE_LIMIT, limit, now);
  }
  let limiter = memoryLimiters.get(limit);
  if (!limiter) {
    limiter = new MemoryRateLimiter(limit, now);
    memoryLimiters.set(limit, limiter);
  }
  return limiter;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const { pathname } = new URL(request.url);

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders(env) });
    }

    if (pathname === '/health') {
      const candidates = modelCandidates(env.GEMINI_MODEL);
      return json(env, {
        ok: true,
        service: SERVICE,
        model: candidates[0],
        fallbackModels: candidates.slice(1),
        geminiKeyConfigured: Boolean(env.GEMINI_API_KEY),
        dailyLimit: readPositiveInt(
          env.RATE_LIMIT_PER_DAY,
          DEFAULT_DAILY_LIMIT,
        ),
        rateLimitStore: env.RATE_LIMIT ? 'kv' : 'memory',
      });
    }

    if (pathname === '/scan') {
      if (request.method !== 'POST') {
        return failure(
          env,
          405,
          'method_not_allowed',
          'POST로만 호출할 수 있어요',
          { headers: { allow: 'POST, OPTIONS' } },
        );
      }
      return handleScan(request, env);
    }

    return failure(env, 404, 'not_found', '없는 경로예요');
  },
} satisfies ExportedHandler<Env>;

/** `POST /scan` — 사진(base64)을 읽어 품목을 돌려준다. */
export async function handleScan(
  request: Request,
  env: Env,
): Promise<Response> {
  // 1) 앱 토큰 — 설정했을 때만 검사한다.
  const appToken = env.APP_TOKEN;
  if (appToken && appToken.length > 0) {
    if (request.headers.get('x-app-token') !== appToken) {
      return failure(env, 401, 'unauthorized', '앱 토큰이 맞지 않아요');
    }
  }

  // 2) 키가 없으면 아무것도 하지 않는다.
  if (!env.GEMINI_API_KEY) {
    return failure(
      env,
      503,
      'not_configured',
      '영수증 인식 서버 설정이 끝나지 않았어요',
    );
  }

  // 3) 본문 크기 — 헤더와 실제 바이트 둘 다 본다.
  const maxBody = readPositiveInt(env.MAX_BODY_BYTES, DEFAULT_MAX_BODY_BYTES);
  const declared = Number.parseInt(
    request.headers.get('content-length') ?? '',
    10,
  );
  if (Number.isFinite(declared) && declared > maxBody) {
    return tooLarge(env);
  }
  let bodyText: string;
  try {
    bodyText = await request.text();
  } catch {
    return failure(env, 400, 'invalid_request', '요청을 읽지 못했어요');
  }
  if (new TextEncoder().encode(bodyText).length > maxBody) {
    return tooLarge(env);
  }

  // 4) 본문 — `{ image, mimeType?, currencyHint? }`.
  let payload: unknown;
  try {
    payload = JSON.parse(bodyText);
  } catch {
    return failure(env, 400, 'invalid_request', '요청 본문이 JSON이 아니에요');
  }
  if (typeof payload !== 'object' || payload === null) {
    return failure(env, 400, 'invalid_request', '요청 본문이 비어 있어요');
  }
  const source = payload as Record<string, unknown>;
  const image = source.image;
  if (typeof image !== 'string' || image.length === 0) {
    return failure(env, 400, 'missing_image', '영수증 사진이 없어요');
  }
  if (!BASE64.test(image)) {
    return failure(env, 400, 'invalid_image', '영수증 사진을 읽을 수 없어요');
  }
  const rawMime = typeof source.mimeType === 'string' ? source.mimeType : '';
  const mimeType = ALLOWED_MIME.has(rawMime) ? rawMime : 'image/jpeg';
  const currencyHint =
    typeof source.currencyHint === 'string' && source.currencyHint.length > 0
      ? source.currencyHint.toUpperCase()
      : undefined;

  // 5) 하루 한도 — Gemini를 부르기 전에 센다.
  const limit = readPositiveInt(env.RATE_LIMIT_PER_DAY, DEFAULT_DAILY_LIMIT);
  const ip =
    request.headers.get('cf-connecting-ip') ??
    request.headers.get('x-forwarded-for')?.split(',')[0]?.trim() ??
    'unknown';
  const decision = await limiterFor(env, limit).hit(await hashIp(ip));
  if (!decision.allowed) {
    return failure(
      env,
      429,
      'rate_limited',
      '오늘 영수증 스캔 횟수를 다 썼어요. 내일 다시 시도해 주세요',
      {
        headers: {
          'retry-after': String(decision.resetSeconds),
          ...rateLimitHeaders(decision),
        },
        rateLimit: decision,
      },
    );
  }

  // 6) Gemini Vision 호출 — 이미지는 이 요청 안에서만 쓰고 어디에도 남기지 않는다.
  //    한도 초과(429)·서버 오류(5xx)면 다음 폴백 모델로 차례로 다시 시도한다.
  const candidates = modelCandidates(env.GEMINI_MODEL);
  let geminiResponse: Response | null = null;
  let usedModel = candidates[0] ?? DEFAULT_MODEL;
  for (const model of candidates) {
    const geminiCall = buildGeminiRequest({
      model,
      apiKey: env.GEMINI_API_KEY,
      imageBase64: image,
      mimeType,
      currencyHint,
    });

    let response: Response;
    try {
      response = await fetch(geminiCall.url, geminiCall.init);
    } catch {
      return failure(
        env,
        502,
        'gemini_unreachable',
        '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
      );
    }

    if (response.ok) {
      geminiResponse = response;
      usedModel = model;
      break;
    }
    if (!isRetryableStatus(response.status)) {
      // 응답 본문은 남기지 않는다(요청 내용이 섞일 수 있다). 상태 코드만 돌려준다.
      return failure(
        env,
        502,
        'gemini_failed',
        '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
      );
    }
  }

  if (geminiResponse === null) {
    return failure(
      env,
      502,
      'gemini_failed',
      '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
    );
  }

  // 7) 응답 정규화.
  let receipt: NormalizedReceipt;
  try {
    receipt = parseGeminiResponse(await geminiResponse.json(), {
      currencyHint,
    });
  } catch (error) {
    if (error instanceof ReceiptParseError) {
      return failure(
        env,
        502,
        'unreadable_receipt',
        '영수증에서 품목을 찾지 못했어요. 다시 스캔해 주세요',
      );
    }
    return failure(
      env,
      502,
      'gemini_failed',
      '영수증을 읽지 못했어요. 잠시 뒤 다시 시도해 주세요',
    );
  }

  if (receipt.items.length === 0) {
    return failure(
      env,
      502,
      'no_items',
      '영수증에서 품목을 찾지 못했어요. 다시 스캔해 주세요',
    );
  }

  return json(
    env,
    {
      ok: true,
      ...receipt,
      // 실제로 결과를 돌려준 모델(폴백으로 바뀌었는지 확인용).
      model: usedModel,
      // `remaining`은 예전 앱과의 호환을 위해 남긴다 — 새 앱은 `rateLimit`을 읽는다.
      remaining: decision.remaining,
      rateLimit: rateLimitInfo(decision),
    },
    200,
    rateLimitHeaders(decision),
  );
}

function tooLarge(env: Env): Response {
  return failure(
    env,
    413,
    'too_large',
    '영수증 사진이 너무 커요. 다시 찍어 주세요',
  );
}
