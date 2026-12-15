/**
 * 하루 호출 한도 — IP 단위 카운터.
 *
 * 영수증 사진과 응답은 저장하지 않는다. 여기 남는 것은 `날짜:IP해시 → 횟수`뿐이고,
 * 원문 IP는 해시로 바꿔 넣는다. KV 바인딩이 없으면 워커 인스턴스 메모리에만 세므로
 * 인스턴스가 바뀌면 초기화된다(개발·소규모 배포용).
 */

/** 남은 횟수와 초기화 시각. */
export interface RateLimitDecision {
  allowed: boolean;
  limit: number;
  remaining: number;
  /** 다음 날 0시(UTC)까지 남은 초. */
  resetSeconds: number;
}

/** 하루 한도 저장소. */
export interface RateLimiter {
  /** [key]의 오늘 사용 횟수를 1 늘리고 한도를 넘었는지 알려 준다. */
  hit(key: string): Promise<RateLimitDecision>;
}

/** UTC 날짜 키 — `2026-12-15`. */
export function dayKey(now: Date): string {
  const year = now.getUTCFullYear();
  const month = String(now.getUTCMonth() + 1).padStart(2, '0');
  const day = String(now.getUTCDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

/** 다음 UTC 0시까지 남은 초. */
export function secondsUntilReset(now: Date): number {
  const next = Date.UTC(
    now.getUTCFullYear(),
    now.getUTCMonth(),
    now.getUTCDate() + 1,
  );
  return Math.max(1, Math.ceil((next - now.getTime()) / 1000));
}

/** IP를 그대로 저장하지 않기 위한 짧은 해시(SHA-256 앞 16바이트). */
export async function hashIp(ip: string): Promise<string> {
  const data = new TextEncoder().encode(`indang-eolma:${ip}`);
  const digest = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(digest).slice(0, 16))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

/** 하루 한도 판단 — 순수 계산이라 그대로 테스트한다. */
export function decideRateLimit(
  count: number,
  limit: number,
  now: Date,
): RateLimitDecision {
  return {
    allowed: count <= limit,
    limit,
    remaining: Math.max(0, limit - count),
    resetSeconds: secondsUntilReset(now),
  };
}

/** 워커 인스턴스 메모리에만 세는 한도 — KV 없이 뜰 때 쓴다. */
export class MemoryRateLimiter implements RateLimiter {
  private readonly counts = new Map<string, number>();
  private readonly limit: number;
  private readonly now: () => Date;

  constructor(limit: number, now: () => Date) {
    this.limit = limit;
    this.now = now;
  }

  async hit(key: string): Promise<RateLimitDecision> {
    const day = dayKey(this.now());
    const scoped = `${day}:${key}`;
    // 날짜가 바뀌면 앞선 날짜 키는 버린다 — 메모리가 무한히 자라지 않게.
    for (const existing of this.counts.keys()) {
      if (!existing.startsWith(`${day}:`)) {
        this.counts.delete(existing);
      }
    }
    const next = (this.counts.get(scoped) ?? 0) + 1;
    this.counts.set(scoped, next);
    return decideRateLimit(next, this.limit, this.now());
  }
}

/** KV에 세는 한도 — 인스턴스가 바뀌어도 유지된다. */
export interface KvLike {
  get(key: string): Promise<string | null>;
  put(key: string, value: string, options?: { expirationTtl?: number }): Promise<void>;
}

export class KvRateLimiter implements RateLimiter {
  private readonly kv: KvLike;
  private readonly limit: number;
  private readonly now: () => Date;

  constructor(kv: KvLike, limit: number, now: () => Date) {
    this.kv = kv;
    this.limit = limit;
    this.now = now;
  }

  async hit(key: string): Promise<RateLimitDecision> {
    const day = dayKey(this.now());
    const scoped = `rl:${day}:${key}`;
    const current = Number.parseInt((await this.kv.get(scoped)) ?? '0', 10);
    const next = Number.isFinite(current) ? current + 1 : 1;
    // 이틀 뒤 자동 만료 — 날짜가 바뀐 키가 쌓이지 않게.
    await this.kv.put(scoped, String(next), { expirationTtl: 60 * 60 * 48 });
    return decideRateLimit(next, this.limit, this.now());
  }
}
