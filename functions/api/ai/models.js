import {
  cloudflareGatewayBaseUrl,
  cloudflareGatewayFallbackToDirect,
  cloudflareGatewayHeaders,
  cloudflareGatewayRoute,
  usesCloudflareGateway,
} from './_cloudflare-gateway.js';

const queryTimeoutMs = 15_000;
const maxRequestBytes = 16 * 1024;
const recommendedModelLimit = 5;
const bailianBaseUrl = 'https://dashscope.aliyuncs.com';
const geminiBaseUrl = 'https://generativelanguage.googleapis.com/v1beta';
const zhipuModels = [
  {
    id: 'glm-5.3-flash',
    displayName: 'GLM-5.3-Flash',
    inputModalities: ['text', 'image', 'video', 'file'],
    contextWindow: 1_000_000,
    maxOutputTokens: 131_072,
  },
  {
    id: 'glm-5.3-flashx',
    displayName: 'GLM-5.3-FlashX',
    inputModalities: ['text', 'image', 'video', 'file'],
    contextWindow: 1_000_000,
    maxOutputTokens: 131_072,
  },
  {
    id: 'glm-5.3',
    displayName: 'GLM-5.3',
    inputModalities: ['text'],
    contextWindow: 1_000_000,
    maxOutputTokens: 131_072,
  },
  {
    id: 'glm-5.2',
    displayName: 'GLM-5.2',
    inputModalities: ['text'],
    contextWindow: 1_000_000,
    maxOutputTokens: 131_072,
  },
  {
    id: 'glm-4.7-flash',
    displayName: 'GLM-4.7-Flash',
    inputModalities: ['text'],
    contextWindow: 131_072,
    maxOutputTokens: 32_768,
  },
];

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

function providerCandidates(env, provider) {
  const candidates = [];
  const gatewayEnabled = usesCloudflareGateway(env, provider);
  let gatewayError = null;
  if (gatewayEnabled) {
    try {
      const baseUrl = cloudflareGatewayBaseUrl(
        env,
        provider,
        provider === 'gemini' ? 'v1' : '',
      );
      candidates.push({
        source: cloudflareGatewayRoute(env, provider),
        url: `${baseUrl}/models`,
        protocol: provider === 'gemini' ? 'gemini' : undefined,
        headers: {
          Accept: 'application/json',
          ...cloudflareGatewayHeaders(env),
        },
        routing: 'cloudflare-gateway',
      });
    } catch (error) {
      gatewayError = error;
    }
  }
  const directEnabled =
    !gatewayEnabled || cloudflareGatewayFallbackToDirect(env);
  if (directEnabled && provider === 'openai' && env.OPENAI_API_KEY?.trim()) {
    candidates.push({
      source: 'OpenAI',
      url: 'https://api.openai.com/v1/models',
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${env.OPENAI_API_KEY.trim()}`,
      },
    });
  }
  if (
    directEnabled &&
    provider === 'deepseek' &&
    env.DEEPSEEK_API_KEY?.trim()
  ) {
    candidates.push({
      source: 'DeepSeek',
      url: 'https://api.deepseek.com/models',
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${env.DEEPSEEK_API_KEY.trim()}`,
      },
    });
  }
  if (
    directEnabled &&
    provider === 'qwen' &&
    env.DASHSCOPE_API_KEY?.trim()
  ) {
    const baseUrl =
      env.BAILIAN_BASE_URL?.trim().replace(/\/+$/, '') || bailianBaseUrl;
    candidates.unshift({
      source: '阿里云百炼 · 千问',
      url: `${baseUrl}/api/v1/models`,
      protocol: 'bailian',
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${env.DASHSCOPE_API_KEY.trim()}`,
      },
    });
  }
  if (
    directEnabled &&
    provider === 'gemini' &&
    env.GEMINI_API_KEY?.trim()
  ) {
    const baseUrl =
      env.GEMINI_BASE_URL?.trim().replace(/\/+$/, '') || geminiBaseUrl;
    candidates.push({
      source: 'Google Gemini API',
      url: `${baseUrl}/models`,
      protocol: 'gemini',
      headers: {
        Accept: 'application/json',
        'x-goog-api-key': env.GEMINI_API_KEY.trim(),
      },
    });
  }
  if (candidates.length === 0 && gatewayError) throw gatewayError;
  return candidates;
}

function zhipuProviderCatalog(env) {
  if (!env.ZHIPU_API_KEY?.trim()) {
    return {
      provider: 'zhipu',
      available: false,
      source: '',
      message: '未配置 ZHIPU_API_KEY 模型查询凭据',
      models: [],
    };
  }
  return {
    provider: 'zhipu',
    available: true,
    source: '智谱 BigModel 官方模型目录',
    message:
      '智谱未提供公开的模型列表接口，此处使用官方文档中兼容 Chat Completions 的文本模型目录',
    models: zhipuModels.map((model) => ({
      ...model,
      ownedBy: 'zhipu',
      createdAt: null,
      outputModalities: ['text'],
    })),
  };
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

function isGeneralTextModel(provider, modelId) {
  const id = modelId.toLowerCase();
  const auxiliary =
    /(embedding|moderation|audio|transcri|tts|whisper|realtime|image|dall-e|sora|search|computer-use|deep-research|davinci|babbage|curie)/;
  if (auxiliary.test(id)) return false;
  if (provider === 'openai') {
    return !/codex/.test(id);
  }
  if (provider === 'gemini') {
    return !/(imagen|veo|aqa|live|native-audio|robotics)/.test(id);
  }
  if (provider === 'qwen') {
    return !/(video|asr|ocr|rerank|voice|image)/.test(id);
  }
  return true;
}

function modelVersion(modelId) {
  const withoutDate = modelId.replace(
    /\d{4}[-.]\d{1,2}[-.]\d{1,2}/g,
    '',
  );
  const match = withoutDate.match(/(\d+)(?:\.(\d+))?/);
  if (!match) return { major: 0, minor: 0 };
  return {
    major: Number(match[1]) || 0,
    minor: Number(match[2]) || 0,
  };
}

function modelTierScore(modelId) {
  const id = modelId.toLowerCase();
  if (/(^|[-_.])(pro|max|ultra|opus)([-_.]|$)/.test(id)) return 4;
  if (/flashx/.test(id)) return 3;
  if (/(^|[-_.])plus([-_.]|$)/.test(id)) return 2;
  if (/(^|[-_.])(mini|flash|nano|haiku|lite)([-_.]|$)/.test(id)) return 0;
  return 1;
}

function isStableModelId(modelId) {
  return !/(preview|experimental|alpha|beta|(^|[-_.])exp([-_.]|$))/.test(
    modelId,
  );
}

function newestGenerationModels(models) {
  const versioned = models
    .map((model) => ({
      model,
      stable: isStableModelId(model.id.toLowerCase()),
      ...modelVersion(model.id.toLowerCase()),
    }))
    .filter((entry) => entry.major > 0);
  if (versioned.length === 0) return models;

  const stable = versioned.filter((entry) => entry.stable);
  const generationCandidates = stable.length > 0 ? stable : versioned;
  const latestMajor = Math.max(
    ...generationCandidates.map((entry) => entry.major),
  );
  return models.filter((model) => {
    const version = modelVersion(model.id.toLowerCase());
    if (version.major === 0) return true;
    if (version.major !== latestMajor) return false;
    return stable.length === 0 || isStableModelId(model.id.toLowerCase());
  });
}

function recommendedModelIds(models) {
  return models
    .map((model, index) => {
      const id = model.id.toLowerCase();
      const version = modelVersion(id);
      return {
        model,
        index,
        stable: isStableModelId(id) ? 1 : 0,
        ...version,
        tier: modelTierScore(id),
      };
    })
    .sort((left, right) => {
      for (const key of ['stable', 'major', 'minor', 'tier']) {
        if (left[key] !== right[key]) return right[key] - left[key];
      }
      const createdDiff =
        Number(right.model.createdAt ?? 0) - Number(left.model.createdAt ?? 0);
      if (createdDiff !== 0) return createdDiff;
      const contextDiff =
        Number(right.model.contextWindow ?? 0) -
        Number(left.model.contextWindow ?? 0);
      if (contextDiff !== 0) return contextDiff;
      return left.index - right.index;
    })
    .slice(0, recommendedModelLimit)
    .map((entry) => entry.model.id);
}

function withRecommendations(provider, state) {
  const models = newestGenerationModels(state.models ?? []);
  return {
    ...state,
    models,
    recommendedModels: recommendedModelIds(models),
  };
}

function normalizeModel(provider, model) {
  const idValue = provider === 'gemini' ? model?.name : model?.model ?? model?.id;
  let id = typeof idValue === 'string' ? idValue.trim() : '';
  if (provider === 'gemini' && id.startsWith('models/')) {
    id = id.slice('models/'.length);
  }
  if (!id) return null;
  if (!isGeneralTextModel(provider, id)) return null;
  if (
    provider === 'gemini' &&
    (!Array.isArray(model?.supportedGenerationMethods) ||
      !model.supportedGenerationMethods.includes('generateContent'))
  ) {
    return null;
  }
  const bailianMetadata = model?.inference_metadata;
  const inputModalities =
    provider === 'openai'
      ? ['text', 'image', 'video']
      : provider === 'gemini'
      ? ['text', 'image']
      : textStrings(
          bailianMetadata?.request_modality ?? model?.input_modalities,
        ).map((item) => item.toLowerCase());
  const outputModalities =
    provider === 'gemini'
      ? ['text']
      : textStrings(
          bailianMetadata?.response_modality ?? model?.output_modalities,
        ).map((item) => item.toLowerCase());
  if (
    provider !== 'openai' &&
    provider !== 'deepseek' &&
    !outputModalities.includes('text')
  ) {
    return null;
  }
  if (provider === 'deepseek' && !outputModalities.includes('text')) return null;
  const publishedAt = Date.parse(model?.published_time ?? '');
  return {
    id,
    displayName:
      typeof model?.name === 'string' && model.name.trim().length > 0
        ? model.name.trim()
        : id,
    ownedBy:
      typeof model?.owned_by === 'string'
        ? model.owned_by
        : typeof model?.provider === 'string'
        ? model.provider
        : provider,
    createdAt: Number.isFinite(Number(model?.created))
      ? Number(model.created)
      : Number.isFinite(publishedAt)
      ? Math.trunc(publishedAt / 1000)
      : null,
    contextWindow: Number.isFinite(
      Number(
        model?.model_info?.context_window ??
          model?.context_window ??
          model?.inputTokenLimit,
      ),
    )
      ? Number(
          model?.model_info?.context_window ??
            model.context_window ??
            model.inputTokenLimit,
        )
      : null,
    maxOutputTokens: Number.isFinite(
      Number(
        model?.model_info?.max_output_tokens ??
          model?.max_output_tokens ??
          model?.outputTokenLimit,
      ),
    )
      ? Number(
          model?.model_info?.max_output_tokens ??
            model.max_output_tokens ??
            model.outputTokenLimit,
        )
      : null,
    inputModalities,
    outputModalities,
  };
}

async function queryGeminiModels(candidate, provider) {
  const models = new Map();
  let pageToken = '';
  for (let page = 0; page < 10; page++) {
    const url = new URL(candidate.url);
    url.searchParams.set('pageSize', '1000');
    if (pageToken) url.searchParams.set('pageToken', pageToken);
    const response = await fetch(url, {
      headers: candidate.headers,
      signal: AbortSignal.timeout(queryTimeoutMs),
    });
    const text = await response.text();
    let payload;
    try {
      payload = JSON.parse(text);
    } catch {
      throw new Error(`Gemini 模型服务返回了无法识别的数据（HTTP ${response.status}）`);
    }
    if (!response.ok) {
      const message =
        payload?.error?.message ?? payload?.message ?? payload?.error;
      throw new Error(
        typeof message === 'string'
          ? message
          : `Gemini 模型查询失败（HTTP ${response.status}）`,
      );
    }
    const rawModels = Array.isArray(payload?.models) ? payload.models : [];
    for (const rawModel of rawModels) {
      const model = normalizeModel(provider, rawModel);
      if (model) models.set(model.id, model);
    }
    const nextPageToken =
      typeof payload?.nextPageToken === 'string'
        ? payload.nextPageToken.trim()
        : '';
    if (!nextPageToken) break;
    pageToken = nextPageToken;
  }
  if (models.size === 0) {
    throw new Error('Gemini 未返回可用于内容生成的模型');
  }
  return { models: [...models.values()], message: null };
}

function bailianModelsUrl(candidate, page) {
  const url = new URL(candidate.url);
  url.searchParams.set('providers', 'qwen');
  url.searchParams.set('capabilities', 'TG');
  url.searchParams.set('language', 'zh-CN');
  url.searchParams.set('page_no', String(page));
  url.searchParams.set('page_size', '100');
  return url;
}

function bailianPermissionsUrl(candidate, page) {
  const url = new URL(`${candidate.url}/permissions`);
  url.searchParams.set('authorization_scope', 'AUTHORIZED');
  url.searchParams.set('action', 'INFERENCE');
  url.searchParams.set('page_no', String(page));
  url.searchParams.set('page_size', '200');
  return url;
}

async function queryBailianPermissions(candidate) {
  const authorized = new Set();
  for (let page = 1; page <= 10; page++) {
    const response = await fetch(bailianPermissionsUrl(candidate, page), {
      headers: candidate.headers,
      signal: AbortSignal.timeout(queryTimeoutMs),
    });
    const text = await response.text();
    let payload;
    try {
      payload = JSON.parse(text);
    } catch {
      throw new Error(`百炼模型授权服务返回了无法识别的数据（HTTP ${response.status}）`);
    }
    if (!response.ok || payload?.success === false) {
      throw new Error(
        payload?.message ??
          `百炼模型授权查询失败（HTTP ${response.status}）`,
      );
    }
    const permissions = Array.isArray(payload?.output?.permissions)
      ? payload.output.permissions
      : [];
    for (const item of permissions) {
      const model = typeof item?.model === 'string' ? item.model.trim() : '';
      if (model && item?.permissions?.inference === true) {
        authorized.add(model);
      }
    }
    const total = Number(payload?.output?.total ?? 0);
    const pageSize = Number(payload?.output?.page_size ?? 200);
    if (permissions.length < pageSize || page * pageSize >= total) break;
  }
  return authorized;
}

async function queryBailianModels(candidate, provider) {
  let authorized = new Set();
  let permissionWarning = null;
  try {
    authorized = await queryBailianPermissions(candidate);
  } catch (error) {
    permissionWarning =
      error instanceof Error ? error.message : '百炼模型授权查询失败';
  }
  const models = new Map();
  for (let page = 1; page <= 10; page++) {
    const response = await fetch(bailianModelsUrl(candidate, page), {
      headers: candidate.headers,
      signal: AbortSignal.timeout(queryTimeoutMs),
    });
    const text = await response.text();
    let payload;
    try {
      payload = JSON.parse(text);
    } catch {
      throw new Error(`百炼模型服务返回了无法识别的数据（HTTP ${response.status}）`);
    }
    if (!response.ok || payload?.success === false) {
      throw new Error(
        payload?.message ??
          `百炼模型查询失败（HTTP ${response.status}）`,
      );
    }
    const rawModels = Array.isArray(payload?.output?.models)
      ? payload.output.models
      : [];
    for (const rawModel of rawModels) {
      const model = normalizeModel(provider, rawModel);
      if (
        model &&
        (authorized.size === 0 || authorized.has(model.id))
      ) {
        models.set(model.id, model);
      }
    }
    const total = Number(payload?.output?.total ?? 0);
    const pageSize = Number(payload?.output?.page_size ?? 100);
    if (rawModels.length < pageSize || page * pageSize >= total) break;
  }
  if (models.size === 0) {
    throw new Error(
      authorized.size === 0
        ? '百炼未返回可用于文本生成的千问模型'
        : '没有同时具备推理权限和文本生成能力的千问模型',
    );
  }
  return {
    models: [...models.values()],
    message: permissionWarning,
  };
}

async function queryModels(candidate, provider) {
  if (candidate.protocol === 'bailian') {
    return queryBailianModels(candidate, provider);
  }
  if (candidate.protocol === 'gemini') {
    return queryGeminiModels(candidate, provider);
  }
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
  return { models, message: null };
}

async function providerCatalog(env, provider) {
  if (provider === 'zhipu') {
    return withRecommendations(provider, zhipuProviderCatalog(env));
  }
  const candidates = providerCandidates(env, provider);
  if (candidates.length === 0) {
    return withRecommendations(provider, {
      provider,
      available: false,
      source: '',
      message: `未配置 ${provider} 模型查询凭据`,
      models: [],
    });
  }

  const failures = [];
  let gatewayFailure = '';
  for (const candidate of candidates) {
    try {
      const result = await queryModels(candidate, provider);
      return withRecommendations(provider, {
        provider,
        available: true,
        source: candidate.source,
        routing: candidate.routing ?? 'direct',
        ...(gatewayFailure
          ? {
              fallbackFrom: cloudflareGatewayRoute(env, provider),
              fallbackReason: gatewayFailure,
            }
          : {}),
        models: result.models,
        ...(result.message ? { message: result.message } : {}),
      });
    } catch (error) {
      const message =
        error instanceof Error ? error.message : `${candidate.source} 查询失败`;
      if (candidate.routing === 'cloudflare-gateway') {
        gatewayFailure = message;
      }
      failures.push(
        candidates.length > 1 ? `${candidate.source}：${message}` : message,
      );
    }
  }
  return withRecommendations(provider, {
    provider,
    available: false,
    source: candidates[0]?.source ?? '',
    message: failures.join('；'),
    models: [],
  });
}

async function getModels({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  let providers;
  try {
    providers = await Promise.all([
      providerCatalog(env, 'openai'),
      providerCatalog(env, 'qwen'),
      providerCatalog(env, 'deepseek'),
      providerCatalog(env, 'zhipu'),
      providerCatalog(env, 'gemini'),
    ]);
  } catch (error) {
    return jsonResponse(
      {
        error:
          error instanceof Error
            ? error.message
            : 'Cloudflare AI Gateway 路由配置无效',
      },
      503,
    );
  }
  return jsonResponse({
    providers: Object.fromEntries(
      providers.map((provider) => [provider.provider, provider]),
    ),
  });
}

async function getModelsWithApiKey({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }
  const contentLength = Number(request.headers.get('Content-Length') ?? 0);
  if (contentLength > maxRequestBytes) {
    return jsonResponse({ error: '模型凭据请求内容过大' }, 413);
  }
  let body;
  try {
    const text = await request.text();
    if (new TextEncoder().encode(text).byteLength > maxRequestBytes) {
      return jsonResponse({ error: '模型凭据请求内容过大' }, 413);
    }
    body = JSON.parse(text);
  } catch {
    return jsonResponse({ error: '模型凭据请求格式无效' }, 400);
  }
  const provider = body?.provider;
  const credentialNames = {
    openai: 'OPENAI_API_KEY',
    qwen: 'DASHSCOPE_API_KEY',
    deepseek: 'DEEPSEEK_API_KEY',
    zhipu: 'ZHIPU_API_KEY',
    gemini: 'GEMINI_API_KEY',
  };
  if (!Object.hasOwn(credentialNames, provider)) {
    return jsonResponse({ error: '不支持的模型服务商' }, 400);
  }
  const apiKey = typeof body?.apiKey === 'string' ? body.apiKey.trim() : '';
  if (
    apiKey.length < 8 ||
    apiKey.length > 512 ||
    /\s/.test(apiKey)
  ) {
    return jsonResponse({ error: 'API Key 格式无效' }, 400);
  }

  const scopedEnv = {
    ...env,
    [credentialNames[provider]]: apiKey,
    AI_GATEWAY_BYOK_PROVIDERS: '',
  };
  const state = await providerCatalog(
    scopedEnv,
    provider,
  );
  return jsonResponse({ providers: { [provider]: state } });
}

export function onRequestGet(context) {
  return getModels(context);
}

export function onRequestPost(context) {
  return getModelsWithApiKey(context);
}

export function onRequestOptions() {
  return new Response(null, {
    status: 204,
    headers: {
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Origin': '*',
    },
  });
}
