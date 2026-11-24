const queryTimeoutMs = 30_000;
const bailianBaseUrl = 'https://dashscope.aliyuncs.com';

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      'Cache-Control': 'no-store',
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

function allowedOrigin(request, env) {
  const origin = request.headers.get('Origin');
  if (!origin) return true;
  const requestOrigin = new URL(request.url).origin;
  if (origin === requestOrigin) return true;
  return (env.AI_ALLOWED_ORIGINS ?? '')
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean)
    .includes(origin);
}

function hasBearerAuthorization(request) {
  const authorization = request.headers.get('Authorization')?.trim() ?? '';
  return /^Bearer\s+\S+$/i.test(authorization);
}

function responseId(value) {
  const id = typeof value === 'string' ? value.trim() : '';
  if (!/^[A-Za-z0-9_-]{1,256}$/.test(id)) {
    throw new Error('responseId 无效');
  }
  return id;
}

function itemId(value) {
  if (typeof value !== 'string' || value.trim().length === 0) return null;
  const id = value.trim();
  if (!/^[A-Za-z0-9_-]{1,256}$/.test(id)) {
    throw new Error('after 参数无效');
  }
  return id;
}

function upstreamError(payload, status) {
  const message =
    payload?.error?.message ?? payload?.message ?? payload?.error;
  return typeof message === 'string'
    ? message
    : `百炼输入项查询失败（HTTP ${status}）`;
}

async function listInputItems({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }
  const apiKey = env.DASHSCOPE_API_KEY?.trim();
  if (!apiKey) {
    return jsonResponse({ error: '未配置 DASHSCOPE_API_KEY' }, 503);
  }

  let id;
  let after;
  let limit;
  let order;
  try {
    const url = new URL(request.url);
    id = responseId(url.searchParams.get('responseId'));
    after = itemId(url.searchParams.get('after'));
    limit = Number(url.searchParams.get('limit') ?? 20);
    if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
      throw new Error('limit 必须在 1 到 100 之间');
    }
    order = url.searchParams.get('order')?.toLowerCase() || 'desc';
    if (!['asc', 'desc'].includes(order)) {
      throw new Error('order 必须为 asc 或 desc');
    }
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }

  const baseUrl =
    env.BAILIAN_BASE_URL?.trim().replace(/\/+$/, '') || bailianBaseUrl;
  const upstreamUrl = new URL(
    `${baseUrl}/compatible-mode/v1/responses/${encodeURIComponent(id)}/input_items`,
  );
  upstreamUrl.searchParams.set('limit', String(limit));
  upstreamUrl.searchParams.set('order', order);
  if (after) upstreamUrl.searchParams.set('after', after);

  let response;
  try {
    response = await fetch(upstreamUrl, {
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      signal: AbortSignal.timeout(queryTimeoutMs),
    });
  } catch {
    return jsonResponse(
      { error: '百炼输入项查询连接超时', upstream: '阿里云百炼 · 千问直连' },
      504,
    );
  }

  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return jsonResponse(
      {
        error: upstreamError(result, response.status),
        upstream: '阿里云百炼 · 千问直连',
      },
      response.status >= 400 && response.status < 500 ? 400 : 502,
    );
  }

  return jsonResponse({
    provider: 'qwen',
    upstream: '阿里云百炼 · 千问直连',
    requestId:
      response.headers.get('x-request-id') ?? result?.request_id ?? null,
    result,
  });
}

export function onRequestGet(context) {
  return listInputItems(context);
}

export function onRequestOptions() {
  return new Response(null, {
    status: 204,
    headers: {
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Origin': '*',
    },
  });
}
