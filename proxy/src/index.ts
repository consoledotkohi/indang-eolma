/**
 * 인당얼마 — 영수증 파싱 프록시 (Cloudflare Workers).
 *
 * Commit 1에서는 헬스체크만 둡니다. 영수증 스캔 엔드포인트(POST /scan)와
 * 1일 10회/IP 요청 제한은 Commit 5에서 붙입니다.
 */

export interface Env {
  /** `wrangler secret put GEMINI_API_KEY` 로 넣는다. 코드·설정에 적지 않는다. */
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
}

const SERVICE = 'indang-eolma-proxy';

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const { pathname } = new URL(request.url);

    if (pathname === '/health') {
      return json({
        ok: true,
        service: SERVICE,
        model: env.GEMINI_MODEL ?? 'gemini-2.5-flash',
        geminiKeyConfigured: Boolean(env.GEMINI_API_KEY),
      });
    }

    if (pathname === '/scan') {
      return json(
        {
          ok: false,
          error: 'not_implemented',
          message: '영수증 스캔은 Commit 5에서 구현됩니다.',
        },
        501,
      );
    }

    return json({ ok: false, error: 'not_found' }, 404);
  },
} satisfies ExportedHandler<Env>;
