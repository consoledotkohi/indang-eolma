import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  buildGeminiPrompt,
  buildGeminiRequest,
  extractJson,
  MAX_ITEMS,
  normalizeReceipt,
  parseGeminiResponse,
  ReceiptParseError,
  TAX_LINE_NAME,
} from '../src/receipt.ts';

/** Gemini가 돌려주는 꼴의 응답. */
function geminiPayload(json: unknown): unknown {
  return {
    candidates: [
      {
        content: {
          parts: [{ text: JSON.stringify(json) }],
        },
        finishReason: 'STOP',
      },
    ],
  };
}

test('정상 영수증을 그대로 정규화한다', () => {
  const receipt = normalizeReceipt(
    {
      storeName: '  훠궈 ',
      currency: 'cny',
      items: [
        { name: '소고기 세트', quantity: 1, unitAmount: 58 },
        { name: '채소 세트', quantity: 1, unitAmount: 22 },
        { name: '음료 · 공깃밥', quantity: 2, unitAmount: 10 },
      ],
      totalAmount: 100,
      confidence: 0.82,
    },
    { currencyHint: 'KRW' },
  );

  assert.equal(receipt.storeName, '훠궈');
  assert.equal(receipt.currency, 'CNY');
  assert.equal(receipt.items.length, 3);
  assert.equal(receipt.items[2]?.quantity, 2);
  assert.equal(receipt.items[2]?.unitAmount, 10);
  assert.equal(receipt.totalAmount, 100);
  assert.equal(receipt.confidence, 0.82);
});

test('문자열·쉼표 금액도 숫자로 읽는다', () => {
  const receipt = normalizeReceipt({
    storeName: '이자카야',
    currency: 'JPY',
    items: [{ name: '사케', qty: '2', amount: '1,200' }],
    total: '2400',
  });

  assert.equal(receipt.items[0]?.quantity, 2);
  assert.equal(receipt.items[0]?.unitAmount, 1200);
  assert.equal(receipt.totalAmount, 2400);
});

test('통화 표기가 이상하면 힌트, 힌트도 없으면 KRW', () => {
  assert.equal(
    normalizeReceipt({ currency: '위안' }, { currencyHint: 'jpy' }).currency,
    'JPY',
  );
  assert.equal(normalizeReceipt({ currency: '' }).currency, 'KRW');
  assert.equal(
    normalizeReceipt({ currency: 'usd' }).currency,
    'USD',
  );
});

test('이름이 비면 기본 이름으로 채운다', () => {
  const receipt = normalizeReceipt({
    storeName: '   ',
    items: [{ quantity: 1, unitAmount: 5 }],
    totalAmount: 5,
  });
  assert.equal(receipt.storeName, '영수증');
  assert.equal(receipt.items[0]?.name, '품목');
});

test('총액이 품목 합보다 크면 세금·봉사료 줄을 넣어 합계를 맞춘다', () => {
  const receipt = normalizeReceipt({
    storeName: '식당',
    currency: 'KRW',
    items: [{ name: '김치찌개', quantity: 2, unitAmount: 9000 }],
    totalAmount: 20000,
  });

  assert.equal(receipt.items.length, 2);
  assert.equal(receipt.items[1]?.name, TAX_LINE_NAME);
  assert.equal(receipt.items[1]?.unitAmount, 2000);
  const sum = receipt.items.reduce(
    (total, item) => total + item.quantity * item.unitAmount,
    0,
  );
  assert.equal(sum, 20000);
  assert.equal(receipt.totalAmount, 20000);
});

test('총액이 품목 합보다 작으면 품목 합을 믿는다(OCR 오류)', () => {
  const receipt = normalizeReceipt({
    items: [{ name: 'A', quantity: 1, unitAmount: 5000 }],
    totalAmount: 3000,
  });
  assert.equal(receipt.items.length, 1);
  assert.equal(receipt.totalAmount, 5000);
});

test('총액이 없으면 품목 합을 쓴다', () => {
  const receipt = normalizeReceipt({
    items: [
      { name: 'A', quantity: 2, unitAmount: 1500 },
      { name: 'B', quantity: 1, unitAmount: 3000 },
    ],
  });
  assert.equal(receipt.totalAmount, 6000);
});

test('금액이 없는 품목은 버리고, 수량은 1 이상 정수로 맞춘다', () => {
  const receipt = normalizeReceipt({
    items: [
      { name: '금액 없음' },
      { name: '수량 0', quantity: 0, unitAmount: 10 },
      { name: '수량 소수', quantity: 2.6, unitAmount: 10 },
    ],
    totalAmount: 30,
  });

  assert.equal(receipt.items.length, 2);
  assert.equal(receipt.items[0]?.quantity, 1);
  assert.equal(receipt.items[1]?.quantity, 3);
});

test('품목은 상한 개수까지만 담는다', () => {
  const items = Array.from({ length: MAX_ITEMS + 5 }, (_, index) => ({
    name: `품목 ${index}`,
    quantity: 1,
    unitAmount: 1000,
  }));
  const receipt = normalizeReceipt({ items, totalAmount: 45000 });
  assert.equal(receipt.items.length, MAX_ITEMS);
});

test('confidence는 0~1로 자른다', () => {
  assert.equal(normalizeReceipt({ confidence: 3 }).confidence, 1);
  assert.equal(normalizeReceipt({ confidence: -1 }).confidence, 0);
  assert.equal(normalizeReceipt({}).confidence, null);
});

test('객체가 아니면 파싱 오류', () => {
  assert.throws(() => normalizeReceipt([]), ReceiptParseError);
  assert.throws(() => normalizeReceipt('nope'), ReceiptParseError);
  assert.throws(() => normalizeReceipt(null), ReceiptParseError);
});

test('코드블록·설명이 섞인 응답에서 JSON만 꺼낸다', () => {
  assert.deepEqual(extractJson('```json\n{"a":1}\n```'), { a: 1 });
  assert.deepEqual(extractJson('결과는 다음과 같습니다: {"a": 2} 입니다'), {
    a: 2,
  });
  assert.throws(() => extractJson(''), ReceiptParseError);
  assert.throws(() => extractJson('그냥 문장'), ReceiptParseError);
});

test('Gemini 응답에서 후보 텍스트를 읽어 정규화한다', () => {
  const receipt = parseGeminiResponse(
    geminiPayload({
      storeName: '타이베이 누가',
      currency: 'TWD',
      items: [{ name: '누가크래커', quantity: 3, unitAmount: 250 }],
      totalAmount: 750,
      confidence: 0.9,
    }),
  );
  assert.equal(receipt.storeName, '타이베이 누가');
  assert.equal(receipt.currency, 'TWD');
  assert.equal(receipt.totalAmount, 750);
});

test('parts가 여러 개면 이어 붙인다', () => {
  const payload = {
    candidates: [
      {
        content: {
          parts: [{ text: '{"storeName":"A",' }, { text: '"items":[],"totalAmount":0}' }],
        },
      },
    ],
  };
  assert.equal(parseGeminiResponse(payload).storeName, 'A');
});

test('후보가 없거나 텍스트가 없으면 ReceiptParseError', () => {
  assert.throws(() => parseGeminiResponse({}), ReceiptParseError);
  assert.throws(() => parseGeminiResponse({ candidates: [] }), ReceiptParseError);
  assert.throws(
    () => parseGeminiResponse({ candidates: [{ content: { parts: [] } }] }),
    ReceiptParseError,
  );
});

test('요청 본문에 이미지·모델·스키마가 들어가고 키는 헤더로만 간다', () => {
  const { url, init } = buildGeminiRequest({
    model: 'gemini-2.5-flash',
    apiKey: 'secret-key',
    imageBase64: 'AAAA',
    mimeType: 'image/jpeg',
    currencyHint: 'cny',
  });

  assert.match(url, /models\/gemini-2\.5-flash:generateContent$/);
  assert.equal(url.includes('secret-key'), false);

  const headers = init.headers as Record<string, string>;
  assert.equal(headers['x-goog-api-key'], 'secret-key');

  const body = JSON.parse(String(init.body)) as {
    contents: { parts: { text?: string; inline_data?: { mime_type: string; data: string } }[] }[];
    generationConfig: { responseMimeType: string; responseSchema: unknown };
  };
  assert.equal(body.generationConfig.responseMimeType, 'application/json');
  assert.ok(body.generationConfig.responseSchema);

  const parts = body.contents[0]?.parts ?? [];
  const image = parts.find((part) => part.inline_data !== undefined);
  assert.equal(image?.inline_data?.mime_type, 'image/jpeg');
  assert.equal(image?.inline_data?.data, 'AAAA');

  const prompt = parts.find((part) => part.text !== undefined)?.text ?? '';
  assert.match(prompt, /CNY/);
  assert.match(prompt, /추측하지 않는다/);
});

test('통화 힌트가 없으면 프롬프트가 통화 표시를 보고 적게 한다', () => {
  const prompt = buildGeminiPrompt();
  assert.match(prompt, /ISO-4217/);
});
