const queryTimeoutMs = 15_000;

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
  const configured = (env.AI_ALLOWED_ORIGINS ?? '')
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean);
  return configured.includes(origin);
}

function hasBearerAuthorization(request) {
  const authorization = request.headers.get('Authorization')?.trim() ?? '';
  return /^Bearer\s+\S+$/i.test(authorization);
}

async function fetchJson(url, headers) {
  const response = await fetch(url, {
    headers,
    signal: AbortSignal.timeout(queryTimeoutMs),
  });
  const text = await response.text();
  let payload;
  try {
    payload = JSON.parse(text);
  } catch {
    throw new Error(`余额服务返回了无法识别的数据（HTTP ${response.status}）`);
  }
  if (!response.ok) {
    const message =
      payload?.errors?.[0]?.message ??
      payload?.error?.message ??
      payload?.message ??
      payload?.error;
    throw new Error(
      typeof message === 'string'
        ? message
        : `余额查询失败（HTTP ${response.status}）`,
    );
  }
  return payload;
}

function unavailable(provider, source, message) {
  return {
    provider,
    source,
    available: false,
    message,
    checkedAt: new Date().toISOString(),
    balances: [],
  };
}

async function cloudflareBalance(env) {
  const provider = 'openai';
  const source = 'Cloudflare AI Gateway';
  const accountId = env.CF_AIG_ACCOUNT_ID?.trim();
  const token =
    env.CF_BILLING_API_TOKEN?.trim() ||
    env.CF_AIG_AUTHORIZATION?.trim();
  if (!accountId || !token) {
    return unavailable(
      provider,
      source,
      '未配置 Cloudflare AI Gateway 余额查询凭据',
    );
  }

  try {
    const payload = await fetchJson(
      `https://api.cloudflare.com/client/v4/accounts/${encodeURIComponent(accountId)}` +
        '/ai-gateway/billing/credit-balance',
      {
        Accept: 'application/json',
        Authorization: `Bearer ${token}`,
      },
    );
    const cents = Number(payload?.result?.balance);
    if (!Number.isFinite(cents)) {
      throw new Error('Cloudflare 未返回有效余额');
    }
    return {
      provider,
      source,
      available: true,
      checkedAt: new Date().toISOString(),
      balances: [{ currency: 'USD', amount: cents / 100 }],
    };
  } catch (error) {
    const message =
      error instanceof Error ? error.message : 'Cloudflare 余额查询失败';
    return unavailable(
      provider,
      source,
      /authentication|unauthorized|forbidden/i.test(message)
        ? 'Cloudflare API 鉴权失败；请配置具备 AI Gateway Read 权限的 CF_BILLING_API_TOKEN'
        : message,
    );
  }
}

async function deepSeekBalance(env) {
  const provider = 'deepseek';
  const source = 'DeepSeek';
  const apiKey = env.DEEPSEEK_API_KEY?.trim();
  if (!apiKey) {
    return unavailable(
      provider,
      source,
      '未配置 DEEPSEEK_API_KEY，无法查询 DeepSeek 余额',
    );
  }

  try {
    const payload = await fetchJson('https://api.deepseek.com/user/balance', {
      Accept: 'application/json',
      Authorization: `Bearer ${apiKey}`,
    });
    const balances = (Array.isArray(payload?.balance_infos)
      ? payload.balance_infos
      : []
    )
      .map((item) => ({
        currency: typeof item?.currency === 'string' ? item.currency : '',
        amount: Number(item?.total_balance),
        grantedAmount: Number(item?.granted_balance),
        toppedUpAmount: Number(item?.topped_up_balance),
      }))
      .filter(
        (item) => item.currency.length > 0 && Number.isFinite(item.amount),
      );
    return {
      provider,
      source,
      available: balances.length > 0,
      sufficient: payload?.is_available === true,
      checkedAt: new Date().toISOString(),
      balances,
      ...(balances.length === 0 ? { message: 'DeepSeek 未返回余额信息' } : {}),
    };
  } catch (error) {
    return unavailable(
      provider,
      source,
      error instanceof Error ? error.message : 'DeepSeek 余额查询失败',
    );
  }
}

async function getBalances({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  const balances = await Promise.all([
    cloudflareBalance(env),
    deepSeekBalance(env),
  ]);
  return jsonResponse({
    balances: Object.fromEntries(
      balances.map((balance) => [balance.provider, balance]),
    ),
  });
}

export function onRequestGet(context) {
  return getBalances(context);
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
