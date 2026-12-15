/**
 * 영수증 응답 정규화 — Gemini가 돌려준 JSON을 앱이 쓰는 모양으로 다듬는다.
 *
 * 이 파일은 순수 함수만 둔다(네트워크·환경변수 없음). `node --test`로 그대로 검증하고,
 * 워커(`index.ts`)는 여기의 [parseGeminiResponse]와 [buildGeminiRequest]만 가져다 쓴다.
 */

/** 영수증 품목 한 줄. */
export interface ReceiptItem {
  name: string;
  quantity: number;
  unitAmount: number;
}

/** 앱에 돌려주는 정규화 결과. */
export interface NormalizedReceipt {
  storeName: string;
  currency: string;
  items: ReceiptItem[];
  totalAmount: number;
  confidence: number | null;
}

/** 인식 결과를 읽지 못했을 때 — 워커가 502로 바꾼다. */
export class ReceiptParseError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ReceiptParseError';
  }
}

/** 품목 수 상한 — 응답 크기와 앱 화면을 지키기 위한 값. */
export const MAX_ITEMS = 40;

/** 품목 이름 길이 상한. */
export const MAX_NAME_LENGTH = 60;

/** 세금·봉사료 줄 이름 — 영수증 총액이 품목 합보다 클 때 차이를 담는다. */
export const TAX_LINE_NAME = '세금 · 봉사료';

const ISO_CURRENCY = /^[A-Z]{3}$/;

/**
 * 모델에게 주는 지시문. 영수증에 적힌 것만 읽고, 모르는 값은 비우게 한다.
 *
 * 금액을 추측하게 두면 검수 화면에서 사용자가 고쳐야 할 오류가 늘어난다.
 */
export function buildGeminiPrompt(currencyHint?: string): string {
  const hint =
    currencyHint && ISO_CURRENCY.test(currencyHint.toUpperCase())
      ? `결제 통화 후보는 ${currencyHint.toUpperCase()}이다. 영수증에 통화 표시가 있으면 그것을 우선한다.`
      : '영수증에 적힌 통화 표시를 보고 ISO-4217 세 글자 코드로 적는다(예: CNY, KRW, JPY, TWD, USD).';
  return [
    '너는 영수증 사진에서 결제 내역을 읽는 도구다.',
    '사진에 보이는 것만 적고, 보이지 않는 값은 추측하지 않는다.',
    hint,
    '품목은 영수증의 각 줄을 그대로 옮긴다. 이름은 영수증에 적힌 언어 그대로 둔다.',
    'unitAmount는 수량 1개 가격, quantity는 수량이다(수량 표시가 없으면 1).',
    'totalAmount는 영수증에 찍힌 결제 총액이다.',
    '금액은 숫자만 적는다(통화 기호·쉼표 없이).',
    '영수증이 아니거나 읽을 수 없으면 items를 빈 배열로 돌려준다.',
    'confidence는 0과 1 사이의 숫자로, 인식이 얼마나 확실한지 적는다.',
  ].join('\n');
}

/** Gemini 호출 본문 — 이미지는 inline_data(base64)로만 보내고 저장하지 않는다. */
export function buildGeminiRequest(options: {
  model: string;
  apiKey: string;
  imageBase64: string;
  mimeType: string;
  currencyHint?: string;
}): { url: string; init: RequestInit } {
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(options.model)}` +
    ':generateContent';

  const body = {
    contents: [
      {
        role: 'user',
        parts: [
          { text: buildGeminiPrompt(options.currencyHint) },
          {
            inline_data: {
              mime_type: options.mimeType,
              data: options.imageBase64,
            },
          },
        ],
      },
    ],
    generationConfig: {
      temperature: 0,
      responseMimeType: 'application/json',
      responseSchema: {
        type: 'OBJECT',
        properties: {
          storeName: { type: 'STRING' },
          currency: { type: 'STRING' },
          items: {
            type: 'ARRAY',
            items: {
              type: 'OBJECT',
              properties: {
                name: { type: 'STRING' },
                quantity: { type: 'INTEGER' },
                unitAmount: { type: 'NUMBER' },
              },
              required: ['name', 'quantity', 'unitAmount'],
            },
          },
          totalAmount: { type: 'NUMBER' },
          confidence: { type: 'NUMBER' },
        },
        required: ['storeName', 'currency', 'items', 'totalAmount'],
      },
    },
  };

  return {
    url,
    init: {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        // 키는 헤더로 보낸다 — URL에 붙이면 프록시 로그에 남을 수 있다.
        'x-goog-api-key': options.apiKey,
      },
      body: JSON.stringify(body),
    },
  };
}

/**
 * 모델 응답에서 JSON을 꺼낸다.
 *
 * `responseMimeType: application/json`이면 순수 JSON이 오지만, 모델이 코드블록으로
 * 감싸 보내는 경우가 있어 ```json 펜스와 앞뒤 설명을 걷어 낸다.
 */
export function extractJson(text: string): unknown {
  const trimmed = text.trim();
  if (trimmed.length === 0) {
    throw new ReceiptParseError('empty_response');
  }

  const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  const inner = fenced?.[1];
  const candidate = (inner ?? trimmed).trim();

  try {
    return JSON.parse(candidate);
  } catch {
    // 본문에 설명이 섞인 경우 첫 `{`부터 마지막 `}`까지만 다시 시도한다.
    const start = candidate.indexOf('{');
    const end = candidate.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        return JSON.parse(candidate.slice(start, end + 1));
      } catch {
        throw new ReceiptParseError('invalid_json');
      }
    }
    throw new ReceiptParseError('invalid_json');
  }
}

/** Gemini `generateContent` 응답에서 정규화된 영수증을 만든다. */
export function parseGeminiResponse(
  payload: unknown,
  options: { currencyHint?: string } = {},
): NormalizedReceipt {
  const text = readCandidateText(payload);
  const raw = extractJson(text);
  return normalizeReceipt(raw, options);
}

/** 후보(candidates)의 parts 텍스트를 이어 붙인다. */
function readCandidateText(payload: unknown): string {
  if (typeof payload !== 'object' || payload === null) {
    throw new ReceiptParseError('invalid_response');
  }
  const candidates = (payload as { candidates?: unknown }).candidates;
  if (!Array.isArray(candidates) || candidates.length === 0) {
    throw new ReceiptParseError('no_candidates');
  }
  const parts = (candidates[0] as { content?: { parts?: unknown } })?.content
    ?.parts;
  if (!Array.isArray(parts)) {
    throw new ReceiptParseError('no_parts');
  }
  const chunks: string[] = [];
  for (const part of parts) {
    const text = (part as { text?: unknown })?.text;
    if (typeof text === 'string' && text.length > 0) {
      chunks.push(text);
    }
  }
  if (chunks.length === 0) {
    throw new ReceiptParseError('no_text');
  }
  return chunks.join('');
}

/**
 * 모델이 준 객체를 앱이 쓰는 모양으로 정규화한다.
 *
 * - 이름이 비면 `영수증`/`품목`.
 * - 통화가 ISO-4217 꼴이 아니면 힌트, 그것도 없으면 KRW.
 * - 총액이 품목 합보다 크면 차액을 `세금 · 봉사료` 줄로 넣어 합계를 맞춘다.
 *   (영수증 총액에는 부가세·봉사료가 포함되지만 품목 줄에는 안 적히는 경우가 많다.)
 * - 총액이 품목 합보다 작으면 OCR 오류로 보고 품목 합을 쓴다.
 */
export function normalizeReceipt(
  raw: unknown,
  options: { currencyHint?: string } = {},
): NormalizedReceipt {
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) {
    throw new ReceiptParseError('invalid_receipt');
  }
  const source = raw as Record<string, unknown>;

  const storeName = readString(source.storeName ?? source.store ?? source.merchant)
    .slice(0, MAX_NAME_LENGTH);

  const currency = readCurrency(source.currency, options.currencyHint);

  const rawItems = Array.isArray(source.items) ? source.items : [];
  const items: ReceiptItem[] = [];
  for (const entry of rawItems) {
    if (items.length >= MAX_ITEMS) {
      break;
    }
    const item = readItem(entry);
    if (item) {
      items.push(item);
    }
  }

  const itemSum = round2(items.reduce((sum, item) => sum + item.quantity * item.unitAmount, 0));
  const rawTotal = readNumber(source.totalAmount ?? source.total);
  let totalAmount = itemSum;

  if (rawTotal !== null && rawTotal > 0) {
    if (items.length > 0 && rawTotal > itemSum + 0.5) {
      const difference = round2(rawTotal - itemSum);
      if (items.length < MAX_ITEMS) {
        items.push({
          name: TAX_LINE_NAME,
          quantity: 1,
          unitAmount: difference,
        });
      }
      totalAmount = round2(itemSum + difference);
    } else if (items.length === 0 || rawTotal >= itemSum - 0.5) {
      totalAmount = round2(rawTotal);
    }
  }

  const confidence = readNumber(source.confidence);

  return {
    storeName: storeName.length > 0 ? storeName : '영수증',
    currency,
    items,
    totalAmount,
    confidence:
      confidence === null ? null : Math.min(1, Math.max(0, confidence)),
  };
}

/** 품목 한 줄 — 이름·수량·단가를 읽는다. 금액을 못 읽으면 버린다. */
function readItem(entry: unknown): ReceiptItem | null {
  if (typeof entry !== 'object' || entry === null) {
    return null;
  }
  const source = entry as Record<string, unknown>;
  const name = readString(source.name ?? source.title ?? source.item)
    .slice(0, MAX_NAME_LENGTH);
  const rawQuantity = readNumber(source.quantity ?? source.qty ?? source.count);
  const rawAmount = readNumber(
    source.unitAmount ?? source.amount ?? source.price ?? source.unitPrice,
  );
  if (rawAmount === null) {
    return null;
  }
  const quantity =
    rawQuantity === null || !Number.isFinite(rawQuantity) || rawQuantity < 1
      ? 1
      : Math.min(999, Math.round(rawQuantity));
  return {
    name: name.length > 0 ? name : '품목',
    quantity,
    unitAmount: Math.max(0, round2(rawAmount)),
  };
}

/** 통화 코드 — ISO-4217 세 글자만 받는다. */
function readCurrency(
  value: unknown,
  currencyHint: string | undefined,
): string {
  const hint =
    typeof currencyHint === 'string' && ISO_CURRENCY.test(currencyHint.toUpperCase())
      ? currencyHint.toUpperCase()
      : 'KRW';
  if (typeof value === 'string') {
    const code = value.trim().toUpperCase();
    if (ISO_CURRENCY.test(code)) {
      return code;
    }
  }
  return hint;
}

/** 문자열로 읽는다 — 쉼표·통화 기호는 걷어 낸다. 없으면 빈 문자열. */
function readString(value: unknown): string {
  if (typeof value === 'string') {
    return value.replace(/[\u0000-\u001f]/g, ' ').trim();
  }
  if (typeof value === 'number' && Number.isFinite(value)) {
    return String(value);
  }
  return '';
}

/** 숫자로 읽는다 — `"1,200"` 같은 문자열도 받는다. 없으면 null. */
function readNumber(value: unknown): number | null {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return value;
  }
  if (typeof value === 'string') {
    const cleaned = value.replace(/[^0-9.-]/g, '');
    if (cleaned.length === 0) {
      return null;
    }
    const parsed = Number.parseFloat(cleaned);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

/** 소수 둘째 자리까지 — 금액 비교가 흔들리지 않게. */
function round2(value: number): number {
  return Math.round(value * 100) / 100;
}
