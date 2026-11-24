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

function gatewayConfigured(env) {
  return Boolean(
    env.CF_AIG_ACCOUNT_ID?.trim() &&
      env.CF_AIG_GATEWAY_ID?.trim() &&
      env.CF_AIG_AUTHORIZATION?.trim(),
  );
}

function gatewayHeaders(env) {
  const headers = {
    Accept: 'application/json',
    'cf-aig-authorization': `Bearer ${env.CF_AIG_AUTHORIZATION.trim()}`,
  };
  const alias = env.CF_AIG_BYOK_ALIAS?.trim();
  if (alias) headers['cf-aig-byok-alias'] = alias;
  return headers;
}

function providerCandidates(env, provider) {
  const candidates = [];
  if (gatewayConfigured(env)) {
    candidates.push({
      source: 'AI Gateway BYOK',
      url:
        `https://gateway.ai.cloudflare.com/v1/${env.CF_AIG_ACCOUNT_ID.trim()}` +
        `/${env.CF_AIG_GATEWAY_ID.trim()}/${provider}/models`,
      headers: gatewayHeaders(env),
    });
  }
  if (provider === 'openai' && env.OPENAI_API_KEY?.trim()) {
    candidates.push({
      source: 'OpenAI',
      url: 'https://api.openai.com/v1/models',
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${env.OPENAI_API_KEY.trim()}`,
      },
    });
  }
  if (provider === 'deepseek' && env.DEEPSEEK_API_KEY?.trim()) {
    candidates.push({
      source: 'DeepSeek',
      url: 'https://api.deepseek.com/models',
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${env.DEEPSEEK_API_KEY.trim()}`,
      },
    });
  }
  return candidates;
}

function textStrings(value) {
  if (!Array.isArray(value)) return constText();
  const values = value
    .filter((item) => typeof item === 'string' && item.trim().length > 0)
    .map((item) => item.trim());
  return values.length === 0 ? constText() : values;
}

function constText() {
  return ['text'];
}

function openAiTextModel(model) {
  const id = typeof model?.id === 'string' ? model.id.trim() : '';
  if (!id) return false;
  return !/(embedding|moderation|audio|transcri|tts|realtime|image|dall-e|sora)/i.test(
    id,
  );
}

function normalizeModel(provider, model) {
  const id = typeof model?.id === 'string' ? model.id.trim() : '';
  if (!id) return null;
  if (provider === 'openai' && !openAiTextModel(model)) return null;
  const inputModalities = textStrings(model?.input_modalities);
  const outputModalities = textStrings(model?.output_modalities);
  if (provider === 'deepseek' && !outputModalities.includes('text')) {
    return null;
  }
  return {
    id,
    displayName:
      typeof model?.name === 'string' && model.name.trim().length > 0
        ? model.name.trim()
        : id,
    ownedBy: typeof model?.owned_by === 'string' ? model.owned_by : provider,
    createdAt: Number.isFinite(Number(model?.created))
      ? Number(model.created)
      : null,
    contextWindow: Number.isFinite(Number(model?.context_window))
      ? Number(model.context_window)
      : null,
    maxOutputTokens: Number.isFinite(Number(model?.max_output_tokens))
      ? Number(model.max_output_tokens)
      : null,
    inputModalities,
    outputModalities,
  };
}

async function queryModels(candidate, provider) {
  const response = await fetch(candidate.url, {
    headers: candidate.headers,
    signal: AbortSignal.timeout(queryTimeoutMs),
  });
  const text = await response.text();
  let payload;
  try {
    payload = JSON.parse(text);
  } catch {
    throw new Error(`模型服务返回了无法识别的数据（HTTP ${response.status}）`);
  }
  if (!response.ok) {
    const message =
      payload?.error?.message ?? payload?.message ?? payload?.error;
    throw new Error(
      typeof message === 'string'
        ? message
        : `模型查询失败（HTTP ${response.status}）`,
    );
  }
  const rawModels = Array.isArray(payload?.data)
    ? payload.data
    : Array.isArray(payload)
    ? payload
    : [];
  const models = rawModels
    .map((model) => normalizeModel(provider, model))
    .filter(Boolean);
  if (models.length === 0) {
    throw new Error('供应商未返回可用于文本生成的模型');
  }
  return models;
}

async function providerCatalog(env, provider) {
  const candidates = providerCandidates(env, provider);
  if (candidates.length === 0) {
    return {
      provider,
      available: false,
      source: '',
      message: `未配置 ${provider} 模型查询凭据`,
      models: [],
    };
  }

  const failures = [];
  for (const candidate of candidates) {
    try {
      return {
        provider,
        available: true,
        source: candidate.source,
        models: await queryModels(candidate, provider),
      };
    } catch (error) {
      failures.push(
        error instanceof Error ? error.message : `${candidate.source} 查询失败`,
      );
    }
  }
  return {
    provider,
    available: false,
    source: candidates[0]?.source ?? '',
    message: failures.join('；'),
    models: [],
  };
}

async function getModels({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  const providers = await Promise.all([
    providerCatalog(env, 'openai'),
    providerCatalog(env, 'deepseek'),
  ]);
  return jsonResponse({
    providers: Object.fromEntries(
      providers.map((provider) => [provider.provider, provider]),
    ),
  });
}

export function onRequestGet(context) {
  return getModels(context);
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
