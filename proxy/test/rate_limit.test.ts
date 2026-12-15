import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  dayKey,
  decideRateLimit,
  hashIp,
  KvRateLimiter,
  MemoryRateLimiter,
  secondsUntilReset,
  type KvLike,
} from '../src/rate_limit.ts';

/** 테스트용 메모리 KV — expirationTtl만 흉내 낸다. */
class FakeKv implements KvLike {
  readonly store = new Map<string, string>();
  readonly puts: { key: string; options?: { expirationTtl?: number } }[] = [];

  async get(key: string): Promise<string | null> {
    return this.store.get(key) ?? null;
  }

  async put(
    key: string,
    value: string,
    options?: { expirationTtl?: number },
  ): Promise<void> {
    this.store.set(key, value);
    this.puts.push({ key, options });
  }
}

test('하루 키는 UTC 날짜다', () => {
  assert.equal(dayKey(new Date('2026-12-15T23:59:59Z')), '2026-12-15');
  assert.equal(dayKey(new Date('2026-12-16T00:00:01Z')), '2026-12-16');
});

test('초기화까지 남은 초는 다음 UTC 0시까지', () => {
  assert.equal(secondsUntilReset(new Date('2026-12-15T00:00:00Z')), 86400);
  assert.equal(secondsUntilReset(new Date('2026-12-15T23:00:00Z')), 3600);
  // 자정을 넘겨도 1초 밑으로 내려가지 않는다.
  assert.equal(secondsUntilReset(new Date('2026-12-15T23:59:59.900Z')), 1);
});

test('한도 판단 — 넘으면 allowed=false, 남은 횟수는 0', () => {
  const now = new Date('2026-12-15T12:00:00Z');
  assert.deepEqual(decideRateLimit(1, 10, now), {
    allowed: true,
    limit: 10,
    remaining: 9,
    resetSeconds: 43200,
  });
  assert.equal(decideRateLimit(10, 10, now).allowed, true);
  const over = decideRateLimit(11, 10, now);
  assert.equal(over.allowed, false);
  assert.equal(over.remaining, 0);
});

test('메모리 한도는 같은 키를 세고, 날짜가 바뀌면 초기화된다', async () => {
  let now = new Date('2026-12-15T09:00:00Z');
  const limiter = new MemoryRateLimiter(2, () => now);

  assert.equal((await limiter.hit('ip-a')).remaining, 1);
  assert.equal((await limiter.hit('ip-a')).remaining, 0);
  const third = await limiter.hit('ip-a');
  assert.equal(third.allowed, false);

  // 다른 IP는 따로 센다.
  assert.equal((await limiter.hit('ip-b')).allowed, true);

  // 날짜가 바뀌면 다시 센다.
  now = new Date('2026-12-16T00:10:00Z');
  assert.equal((await limiter.hit('ip-a')).allowed, true);
});

test('KV 한도는 날짜별 키에 횟수를 적고 이틀 뒤 만료시킨다', async () => {
  const kv = new FakeKv();
  const limiter = new KvRateLimiter(
    kv,
    2,
    () => new Date('2026-12-15T09:00:00Z'),
  );

  assert.equal((await limiter.hit('abc')).remaining, 1);
  assert.equal((await limiter.hit('abc')).remaining, 0);
  assert.equal((await limiter.hit('abc')).allowed, false);

  assert.equal(kv.store.get('rl:2026-12-15:abc'), '3');
  assert.equal(kv.puts[0]?.options?.expirationTtl, 60 * 60 * 48);
});

test('IP 해시는 원문을 담지 않고 같은 IP면 같은 값이다', async () => {
  const a = await hashIp('203.0.113.7');
  const b = await hashIp('203.0.113.7');
  const c = await hashIp('203.0.113.8');

  assert.equal(a, b);
  assert.notEqual(a, c);
  assert.equal(a.length, 32);
  assert.equal(a.includes('203'), false);
});
