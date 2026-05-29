// Cloudflare Worker — DeepSeek API SSE-streaming proxy
// API Key stored in Cloudflare Secret (env.DEEPSEEK_API_KEY), never exposed to client

const DEEPSEEK_API = 'https://api.deepseek.com/v1/chat/completions';
const TIMEOUT_MS = 45_000; // 45s — under Worker's CPU limit

function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, Accept',
    'Access-Control-Max-Age': '86400',
  };
}

async function handleRequest(request, env) {
  // ── CORS preflight ──
  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: corsHeaders() });
  }

  // ── Route guard ──
  const url = new URL(request.url);
  if (request.method !== 'POST' || !url.pathname.endsWith('/v1/chat/completions')) {
    return new Response('Not Found', { status: 404, headers: corsHeaders() });
  }

  // ── Read client body ──
  let body;
  try {
    body = await request.text();
  } catch {
    return new Response('{"error":"Failed to read request body"}', {
      status: 400,
      headers: { 'Content-Type': 'application/json', ...corsHeaders() },
    });
  }

  // ── Forward to DeepSeek with timeout ──
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);

  let deepseekResponse;
  try {
    deepseekResponse = await fetch(DEEPSEEK_API, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${env.DEEPSEEK_API_KEY}`,
        'Accept': 'text/event-stream',
      },
      body,
      signal: controller.signal,
    });
  } catch (err) {
    clearTimeout(timer);
    const message = err.name === 'AbortError'
      ? 'Upstream timeout'
      : `Upstream connection failed: ${err.message}`;
    return new Response(JSON.stringify({ error: message }), {
      status: 504,
      headers: { 'Content-Type': 'application/json', ...corsHeaders() },
    });
  }
  clearTimeout(timer);

  // ── Error forwarding (non-200 from DeepSeek) ──
  if (!deepseekResponse.ok) {
    let errorBody;
    try {
      errorBody = await deepseekResponse.text();
    } catch {
      errorBody = '{"error":"Failed to read upstream error"}';
    }
    return new Response(errorBody, {
      status: deepseekResponse.status,
      statusText: deepseekResponse.statusText,
      headers: { 'Content-Type': 'application/json', ...corsHeaders() },
    });
  }

  // ── SSE streaming: passthrough DeepSeek response body chunk-by-chunk ──
  return new Response(deepseekResponse.body, {
    status: 200,
    headers: {
      'Content-Type': 'text/event-stream',
      'Cache-Control': 'no-cache, no-store, no-transform, must-revalidate',
      'Connection': 'keep-alive',
      'X-Content-Type-Options': 'nosniff',
      ...corsHeaders(),
    },
  });
}

export default {
  async fetch(request, env) {
    try {
      return await handleRequest(request, env);
    } catch (err) {
      return new Response(
        JSON.stringify({ error: `Worker error: ${err.message}` }),
        {
          status: 500,
          headers: { 'Content-Type': 'application/json', ...corsHeaders() },
        }
      );
    }
  },
};
