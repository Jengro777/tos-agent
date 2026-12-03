import {
  cloudflareGatewayBaseUrl,
  cloudflareGatewayFallbackToDirect,
  cloudflareGatewayHeaders,
  cloudflareGatewayJsonHeaders,
  cloudflareGatewayRoute,
  usesCloudflareGateway,
} from './_cloudflare-gateway.js';

const maxRequestBytes = 70 * 1024 * 1024;
const maxPromptCharacters = 512;
const maxReferenceBytes = 20 * 1024 * 1024;
const maxOpenAiVideoBytes = 50 * 1024 * 1024;
const bailianBaseUrl = 'https://dashscope.aliyuncs.com';
const zhipuBaseUrl = 'https://open.bigmodel.cn/api/paas/v4';
const geminiBaseUrl = 'https://generativelanguage.googleapis.com/v1beta';
const supportedProviders = new Set(['openai', 'qwen', 'zhipu', 'gemini']);

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      'Cache-Control': 'no-store',
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

function isPlainObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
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

function providerLabel(provider) {
  if (provider === 'openai') return 'OpenAI';
  if (provider === 'qwen') return '阿里云百炼 · 千问直连';
  if (provider === 'gemini') return 'Google Gemini API';
  return '智谱 BigModel 直连';
}

function resolveVideoProvider(env, requestedProvider) {
  const requested =
    typeof requestedProvider === 'string'
      ? requestedProvider.trim().toLowerCase()
      : '';
  const configured = env.AI_VIDEO_PROVIDER?.trim().toLowerCase() ?? '';
  const provider = requested || configured || 'zhipu';
  if (!supportedProviders.has(provider)) {
    throw new Error('不支持的视频生成服务商');
  }
  return provider;
}

function directProviderConfig(env, provider) {
  if (provider === 'openai') {
    const apiKey = env.OPENAI_API_KEY?.trim();
    if (!apiKey) throw new Error('OpenAI 视频生成未配置 OPENAI_API_KEY');
    return {
      baseUrl: 'https://api.openai.com/v1',
      headers: { Authorization: `Bearer ${apiKey}` },
      route: 'OpenAI 直连',
      routing: 'direct',
    };
  }

  if (provider === 'qwen') {
    const apiKey = env.DASHSCOPE_API_KEY?.trim();
    if (!apiKey) {
      throw new Error('千问视频生成未配置 DASHSCOPE_API_KEY');
    }
    return {
      baseUrl:
        env.BAILIAN_BASE_URL?.trim().replace(/\/+$/, '') || bailianBaseUrl,
      headers: {
        Authorization: `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
        'X-DashScope-Async': 'enable',
      },
      route: '阿里云百炼 · 千问直连',
      routing: 'direct',
    };
  }

  if (provider === 'gemini') {
    const apiKey = env.GEMINI_API_KEY?.trim();
    if (!apiKey) throw new Error('Gemini 视频生成未配置 GEMINI_API_KEY');
    return {
      baseUrl:
        env.GEMINI_BASE_URL?.trim().replace(/\/+$/, '') || geminiBaseUrl,
      headers: {
        'x-goog-api-key': apiKey,
        'Content-Type': 'application/json',
      },
      route: 'Google Gemini API 直连',
      routing: 'direct',
    };
  }

  const apiKey = env.ZHIPU_API_KEY?.trim();
  if (!apiKey) throw new Error('智谱视频生成未配置 ZHIPU_API_KEY');
  return {
    baseUrl: env.ZHIPU_BASE_URL?.trim().replace(/\/+$/, '') || zhipuBaseUrl,
    headers: {
      Authorization: `Bearer ${apiKey}`,
      'Content-Type': 'application/json',
    },
    route: '智谱 BigModel 直连',
    routing: 'direct',
  };
}

function gatewayProviderConfig(env, provider) {
  if (provider === 'openai') {
    return {
      baseUrl: cloudflareGatewayBaseUrl(env, 'openai'),
      headers: cloudflareGatewayHeaders(env),
      route: cloudflareGatewayRoute(env, 'openai'),
      routing: 'cloudflare-gateway',
    };
  }
  if (provider === 'gemini') {
    return {
      baseUrl: cloudflareGatewayBaseUrl(env, 'gemini', 'v1beta'),
      headers: cloudflareGatewayJsonHeaders(env),
      route: cloudflareGatewayRoute(env, 'gemini'),
      routing: 'cloudflare-gateway',
    };
  }
  throw new Error(`${provider} 不支持 Cloudflare AI Gateway BYOK`);
}

function providerConfigs(env, provider) {
  const gatewayEnabled = usesCloudflareGateway(env, provider);
  const configs = [];
  let gatewayError = null;
  if (gatewayEnabled) {
    try {
      configs.push(gatewayProviderConfig(env, provider));
    } catch (error) {
      gatewayError = error;
    }
  }
  if (!gatewayEnabled || cloudflareGatewayFallbackToDirect(env)) {
    try {
      configs.push(directProviderConfig(env, provider));
    } catch (error) {
      if (configs.length === 0) throw gatewayError ?? error;
    }
  }
  return configs;
}

async function runAcrossConfigs(configs, operation, timeoutMessage) {
  let fallbackFrom = null;
  let fallbackReason = null;
  let lastFailure = null;
  for (const config of configs) {
    let result;
    try {
      result = await operation(config);
    } catch (error) {
      lastFailure = {
        error:
          error instanceof Error && error.message
            ? error.message
            : timeoutMessage,
        status: 504,
        upstream: config.route,
      };
      if (config.routing === 'cloudflare-gateway') {
        fallbackFrom = config.route;
        fallbackReason = lastFailure.error;
      }
      continue;
    }
    if (result?.error) {
      const status = result.status ?? 502;
      lastFailure = {
        error: result.error,
        status: status >= 400 && status < 500 ? 400 : 502,
        upstream: config.route,
      };
      if (config.routing === 'cloudflare-gateway') {
        fallbackFrom = config.route;
        fallbackReason = lastFailure.error;
      }
      continue;
    }
    return { result, config, fallbackFrom, fallbackReason };
  }
  return { lastFailure, fallbackFrom, fallbackReason };
}

function upstreamError(payload, fallback) {
  const message =
    payload?.error?.message ??
    payload?.output?.message ??
    payload?.message ??
    payload?.error;
  return typeof message === 'string' ? message : fallback;
}

function normalizeStatus(value) {
  const normalized =
    typeof value === 'string' ? value.trim().toUpperCase() : '';
  switch (normalized) {
    case 'SUCCESS':
    case 'SUCCEEDED':
    case 'COMPLETED':
      return 'SUCCEEDED';
    case 'FAIL':
    case 'FAILED':
      return 'FAILED';
    case 'CANCEL':
    case 'CANCELED':
    case 'CANCELLED':
      return 'CANCELED';
    case 'QUEUED':
      return 'PENDING';
    case 'PROCESSING':
    case 'IN_PROGRESS':
    case 'RUNNING':
    case 'PENDING':
      return 'RUNNING';
    default:
      return 'UNKNOWN';
  }
}

function mediaUrl(value) {
  if (typeof value !== 'string' || value.length === 0) {
    throw new Error('视频参考图地址无效');
  }
  if (value.startsWith('data:')) {
    if (
      !/^data:image\/(?:png|jpeg|webp);base64,[A-Za-z0-9+/]+={0,2}$/.test(
        value,
      )
    ) {
      throw new Error('视频参考图仅支持 PNG、JPEG 或 WebP Data URL');
    }
    if (new TextEncoder().encode(value).byteLength > maxReferenceBytes) {
      throw new Error('视频参考图过大');
    }
    return value;
  }
  let parsed;
  try {
    parsed = new URL(value);
  } catch {
    throw new Error('视频参考图地址无效');
  }
  if (parsed.protocol !== 'https:' || parsed.username || parsed.password) {
    throw new Error('视频参考图必须使用 HTTPS 地址');
  }
  return value;
}

function bytesToBase64(bytes) {
  const chunkSize = 0x8000;
  const chunks = [];
  for (let offset = 0; offset < bytes.length; offset += chunkSize) {
    chunks.push(
      String.fromCharCode(
        ...bytes.subarray(offset, Math.min(offset + chunkSize, bytes.length)),
      ),
    );
  }
  return btoa(chunks.join(''));
}

async function referenceBlob(value) {
  if (value.startsWith('data:')) {
    const match = /^data:(image\/(?:png|jpeg|webp));base64,(.+)$/s.exec(value);
    if (!match) throw new Error('视频参考图数据格式无效');
    return new Blob([Uint8Array.from(atob(match[2]), (char) => char.charCodeAt(0))], {
      type: match[1],
    });
  }
  let response;
  try {
    response = await fetch(value, {
      headers: { Accept: 'image/png,image/jpeg,image/webp' },
      signal: AbortSignal.timeout(20_000),
    });
  } catch {
    throw new Error('无法读取视频参考图');
  }
  if (!response.ok) throw new Error('无法读取视频参考图');
  const declaredLength = Number(response.headers.get('Content-Length') ?? 0);
  if (declaredLength > maxReferenceBytes) throw new Error('视频参考图过大');
  const mimeType = (response.headers.get('Content-Type') ?? '')
    .split(';')[0]
    .trim()
    .toLowerCase();
  if (!['image/png', 'image/jpeg', 'image/webp'].includes(mimeType)) {
    throw new Error('视频参考图仅支持 PNG、JPEG 或 WebP');
  }
  const bytes = await response.arrayBuffer();
  if (bytes.byteLength > maxReferenceBytes) throw new Error('视频参考图过大');
  return new Blob([bytes], { type: mimeType });
}

async function videoResponse(response, fallbackError) {
  if (!response.ok) throw new Error(fallbackError);
  const declaredLength = Number(response.headers.get('Content-Length') ?? 0);
  if (declaredLength > maxOpenAiVideoBytes) {
    throw new Error('生成视频超过 50MB，无法回填');
  }
  const bytes = new Uint8Array(await response.arrayBuffer());
  if (bytes.length === 0) throw new Error('生成视频内容为空');
  if (bytes.length > maxOpenAiVideoBytes) {
    throw new Error('生成视频超过 50MB，无法回填');
  }
  const mimeType = (response.headers.get('Content-Type') ?? 'video/mp4')
    .split(';')[0]
    .trim()
    .toLowerCase();
  return {
    base64: bytesToBase64(bytes),
    mimeType: mimeType.startsWith('video/') ? mimeType : 'video/mp4',
  };
}

async function downloadVideo(value, headers = {}) {
  let response;
  try {
    response = await fetch(value, {
      headers: {
        ...headers,
        Accept: 'video/mp4,video/webm,video/quicktime',
      },
      signal: AbortSignal.timeout(120_000),
    });
  } catch {
    throw new Error('无法下载生成视频');
  }
  return videoResponse(response, '无法下载生成视频');
}

async function attachVideoBytes(task) {
  if (
    task.status !== 'SUCCEEDED' ||
    task.video ||
    !Array.isArray(task.urls) ||
    task.urls.length === 0
  ) {
    return task;
  }
  try {
    return { ...task, video: await downloadVideo(task.urls[0]) };
  } catch {
    return task;
  }
}

function normalizedTask({
  provider,
  taskId,
  status,
  requestId,
  message,
  urls = [],
  coverUrls = [],
  model = null,
  video = null,
}) {
  return {
    provider,
    taskId: taskId || '',
    status: normalizeStatus(status),
    requestId: requestId || null,
    message: message || null,
    model,
    urls: urls.filter((url) => typeof url === 'string' && url.length > 0),
    coverUrls: coverUrls.filter(
      (url) => typeof url === 'string' && url.length > 0,
    ),
    ...(video ? { video } : {}),
  };
}

function openAiSize(value) {
  const normalized = typeof value === 'string' ? value.replace('*', 'x') : '';
  if (['720x1280', '1280x720', '1024x1792', '1792x1024'].includes(normalized)) {
    return normalized;
  }
  const [width, height] = normalized.split('x').map(Number);
  if (Number.isFinite(width) && Number.isFinite(height) && width > height) {
    return '1280x720';
  }
  return '720x1280';
}

function qwenModel(env, requestedModel, hasImage) {
  if (typeof requestedModel === 'string' && requestedModel.trim()) {
    return requestedModel.trim();
  }
  return hasImage
    ? env.QWEN_VIDEO_I2V_MODEL?.trim() || 'wan2.6-i2v-flash'
    : env.QWEN_VIDEO_T2V_MODEL?.trim() || 'wan2.6-t2v';
}

function qwenSize(size, hasImage) {
  const normalized =
    typeof size === 'string' ? size.replace('*', 'x').trim() : '1920x1080';
  if (hasImage) {
    const [width, height] = normalized.split('x').map(Number);
    return Math.max(width || 0, height || 0) >= 1920 ? '1080P' : '720P';
  }
  if (['1280x720', '720x1280', '960x960'].includes(normalized)) {
    return normalized.replace('x', '*');
  }
  if (['832x480', '480x832', '624x624'].includes(normalized)) {
    return normalized.replace('x', '*');
  }
  if (['1080x1920'].includes(normalized)) {
    return '1080*1920';
  }
  if (['1024x1024', '960x960'].includes(normalized)) {
    return '1440*1440';
  }
  return '1920*1080';
}

function durationFor(provider, value) {
  const parsed = Number(value);
  if (provider === 'openai') {
    return [4, 8, 12].includes(parsed) ? parsed : 4;
  }
  if (provider === 'zhipu') {
    return [5, 10].includes(parsed) ? parsed : 5;
  }
  if (provider === 'gemini') {
    return [4, 6, 8].includes(parsed) ? parsed : 8;
  }
  return Number.isInteger(parsed) && parsed >= 2 && parsed <= 15 ? parsed : 5;
}

async function submitOpenAi(config, {
  prompt,
  model,
  imageUrls,
  size,
  duration,
}) {
  const form = new FormData();
  form.set('model', model);
  form.set('prompt', prompt);
  form.set('size', openAiSize(size));
  form.set('seconds', String(duration));
  if (imageUrls.length === 1) {
    const blob = await referenceBlob(imageUrls[0]);
    const extension = blob.type === 'image/png' ? 'png' : 'jpg';
    form.set('input_reference', blob, `product-reference.${extension}`);
  }
  const response = await fetch(`${config.baseUrl}/videos`, {
    method: 'POST',
    headers: config.headers,
    body: form,
    signal: AbortSignal.timeout(45_000),
  });
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, 'OpenAI 视频任务提交失败'),
      status: response.status,
    };
  }
  return normalizedTask({
    provider: 'openai',
    taskId: result?.id,
    status: result?.status,
    requestId: response.headers.get('x-request-id'),
    message: result?.error?.message,
    model: result?.model || model,
  });
}

async function submitQwen(config, {
  prompt,
  model,
  imageUrls,
  size,
  duration,
  withAudio,
}) {
  const hasImage = imageUrls.length === 1;
  const response = await fetch(
    `${config.baseUrl}/api/v1/services/aigc/video-generation/video-synthesis`,
    {
      method: 'POST',
      headers: config.headers,
      body: JSON.stringify({
        model,
        input: {
          prompt,
          ...(hasImage ? { img_url: imageUrls[0] } : {}),
        },
        parameters: {
          ...(hasImage ? { resolution: qwenSize(size, true) } : { size: qwenSize(size, false) }),
          duration,
          prompt_extend: true,
          shot_type: 'single',
          watermark: false,
          ...(hasImage ? { audio: withAudio } : {}),
        },
      }),
      signal: AbortSignal.timeout(45_000),
    },
  );
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, '千问视频任务提交失败'),
      status: response.status,
    };
  }
  const output = result?.output ?? {};
  return normalizedTask({
    provider: 'qwen',
    taskId: output.task_id,
    status: output.task_status,
    requestId: result?.request_id,
    message: output.message,
    model,
  });
}

async function submitZhipu(config, {
  prompt,
  model,
  imageUrls,
  quality,
  withAudio,
  size,
  fps,
  duration,
}) {
  const response = await fetch(`${config.baseUrl}/videos/generations`, {
    method: 'POST',
    headers: config.headers,
    body: JSON.stringify({
      model,
      prompt,
      quality,
      with_audio: withAudio,
      size,
      fps,
      duration,
      ...(imageUrls.length === 1
        ? { image_url: imageUrls[0] }
        : imageUrls.length === 2
          ? { image_url: imageUrls }
          : {}),
    }),
    signal: AbortSignal.timeout(35_000),
  });
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, '智谱视频任务提交失败'),
      status: response.status,
    };
  }
  return normalizedTask({
    provider: 'zhipu',
    taskId: result?.id,
    status: result?.task_status,
    requestId: result?.request_id,
    message: result?.message,
    model,
  });
}

async function submitGemini(config, {
  prompt,
  model,
  imageUrls,
  size,
  duration,
}) {
  let image;
  if (imageUrls.length === 1) {
    const blob = await referenceBlob(imageUrls[0]);
    const bytes = new Uint8Array(await blob.arrayBuffer());
    image = {
      bytesBase64Encoded: bytesToBase64(bytes),
      mimeType: blob.type,
    };
  }
  const normalizedSize =
    typeof size === 'string' ? size.replace('*', 'x') : '1920x1080';
  const [width, height] = normalizedSize.split('x').map(Number);
  const aspectRatio =
    Number.isFinite(width) && Number.isFinite(height) && height > width
      ? '9:16'
      : '16:9';
  const response = await fetch(
    `${config.baseUrl}/models/${encodeURIComponent(model)}:predictLongRunning`,
    {
      method: 'POST',
      headers: config.headers,
      body: JSON.stringify({
        instances: [
          {
            prompt,
            ...(image ? { image } : {}),
          },
        ],
        parameters: {
          aspectRatio,
          durationSeconds: duration,
          resolution: '720p',
        },
      }),
      signal: AbortSignal.timeout(45_000),
    },
  );
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, 'Gemini 视频任务提交失败'),
      status: response.status,
    };
  }
  return normalizedTask({
    provider: 'gemini',
    taskId:
      typeof result?.name === 'string'
        ? result.name
        : typeof result?.operation?.name === 'string'
          ? result.operation.name
          : '',
    status: result?.done === true ? 'SUCCEEDED' : 'RUNNING',
    requestId:
      response.headers.get('x-goog-request-id') ??
      response.headers.get('x-request-id'),
    message: result?.error?.message,
    model,
  });
}

async function submitVideo({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  const contentLength = Number(request.headers.get('Content-Length') ?? 0);
  if (contentLength > maxRequestBytes) {
    return jsonResponse({ error: 'AI 视频请求内容过大' }, 413);
  }
  let body;
  try {
    const text = await request.text();
    if (new TextEncoder().encode(text).byteLength > maxRequestBytes) {
      return jsonResponse({ error: 'AI 视频请求内容过大' }, 413);
    }
    body = JSON.parse(text);
  } catch {
    return jsonResponse({ error: 'AI 视频请求格式无效' }, 400);
  }
  if (!isPlainObject(body)) {
    return jsonResponse({ error: 'AI 视频请求格式无效' }, 400);
  }

  const prompt = typeof body.prompt === 'string' ? body.prompt.trim() : '';
  if (!prompt) return jsonResponse({ error: '请输入视频生成提示词' }, 400);
  if (prompt.length > maxPromptCharacters) {
    return jsonResponse({ error: '视频提示词不能超过 512 个字符' }, 400);
  }

  const rawImages =
    body.imageUrls ?? (body.imageUrl === undefined ? [] : [body.imageUrl]);
  if (!Array.isArray(rawImages) || rawImages.length > 2) {
    return jsonResponse({ error: '视频参考图必须为 1 至 2 张' }, 400);
  }
  let imageUrls;
  try {
    imageUrls = rawImages.map(mediaUrl);
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }

  let provider;
  try {
    provider = resolveVideoProvider(env, body.provider);
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }
  if (provider !== 'zhipu' && imageUrls.length > 1) {
    return jsonResponse(
      { error: `${providerLabel(provider)} 当前仅支持 1 张视频参考图` },
      400,
    );
  }

  const hasImage = imageUrls.length > 0;
  const model =
    (typeof body.model === 'string' && body.model.trim()) ||
    (provider === 'openai'
      ? env.OPENAI_VIDEO_MODEL?.trim() || 'sora-2'
      : provider === 'qwen'
        ? qwenModel(env, null, hasImage)
        : provider === 'gemini'
          ? env.GEMINI_VIDEO_MODEL?.trim() ||
            'veo-3.1-fast-generate-preview'
          : env.ZHIPU_VIDEO_MODEL?.trim() || 'cogvideox-3');
  if (!/^[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}$/.test(model)) {
    return jsonResponse({ error: '视频模型名称无效' }, 400);
  }
  const quality =
    body.quality === 'speed' || body.quality === 'quality'
      ? body.quality
      : 'quality';
  const size =
    typeof body.size === 'string' && /^\d{3,4}[x*]\d{3,4}$/.test(body.size)
      ? body.size
      : '1920x1080';
  const fps = Number(body.fps ?? 30);
  if (provider === 'zhipu' && ![30, 60].includes(fps)) {
    return jsonResponse({ error: '视频帧率仅支持 30 或 60' }, 400);
  }
  const duration = durationFor(provider, body.duration);

  let configs;
  try {
    configs = providerConfigs(env, provider);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }

  const attempt = await runAcrossConfigs(
    configs,
    (config) =>
      provider === 'openai'
        ? submitOpenAi(config, {
            prompt,
            model,
            imageUrls,
            size,
            duration,
          })
        : provider === 'qwen'
          ? submitQwen(config, {
              prompt,
              model,
              imageUrls,
              size,
              duration,
              withAudio: body.withAudio !== false,
            })
          : provider === 'gemini'
            ? submitGemini(config, {
                prompt,
                model,
                imageUrls,
                size,
                duration,
              })
            : submitZhipu(config, {
                prompt,
                model,
                imageUrls,
                quality,
                withAudio: body.withAudio !== false,
                size,
                fps,
                duration,
              }),
    `${providerLabel(provider)}视频任务提交超时`,
  );
  if (!attempt.result) {
    return jsonResponse(
      {
        error: attempt.lastFailure?.error ?? '视频任务提交失败',
        upstream: attempt.lastFailure?.upstream,
        ...(attempt.fallbackFrom
          ? {
              fallbackFrom: attempt.fallbackFrom,
              fallbackReason: attempt.fallbackReason,
            }
          : {}),
      },
      attempt.lastFailure?.status ?? 502,
    );
  }
  return jsonResponse({
    ...attempt.result,
    upstream: attempt.config.route,
    ...(attempt.fallbackFrom
      ? {
          fallbackFrom: attempt.fallbackFrom,
          fallbackReason: attempt.fallbackReason,
          fallbackUsed: true,
        }
      : {}),
  });
}

async function openAiContent(config, taskId) {
  const response = await fetch(
    `${config.baseUrl}/videos/${encodeURIComponent(taskId)}/content`,
    {
      headers: { ...config.headers, Accept: 'video/mp4' },
      signal: AbortSignal.timeout(120_000),
    },
  );
  if (!response.ok) return null;
  return videoResponse(response, '无法下载 OpenAI 生成视频');
}

async function queryOpenAi(config, taskId) {
  const response = await fetch(
    `${config.baseUrl}/videos/${encodeURIComponent(taskId)}`,
    {
      headers: config.headers,
      signal: AbortSignal.timeout(30_000),
    },
  );
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, 'OpenAI 视频任务查询失败'),
      status: response.status,
    };
  }
  const status = normalizeStatus(result?.status);
  const video =
    status === 'SUCCEEDED' ? await openAiContent(config, taskId) : null;
  return normalizedTask({
    provider: 'openai',
    taskId: result?.id || taskId,
    status,
    requestId: response.headers.get('x-request-id'),
    message: result?.error?.message,
    model: result?.model,
    video,
  });
}

async function queryQwen(config, taskId) {
  const response = await fetch(
    `${config.baseUrl}/api/v1/tasks/${encodeURIComponent(taskId)}`,
    {
      headers: {
        Authorization: config.headers.Authorization,
        Accept: 'application/json',
      },
      signal: AbortSignal.timeout(30_000),
    },
  );
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, '千问视频任务查询失败'),
      status: response.status,
    };
  }
  const output = result?.output ?? {};
  const urls = [
    output.video_url,
    ...(Array.isArray(output.results)
      ? output.results.map((item) => item?.url)
      : []),
  ];
  return attachVideoBytes(normalizedTask({
    provider: 'qwen',
    taskId: output.task_id || taskId,
    status: output.task_status,
    requestId: result?.request_id,
    message: output.message,
    urls,
    coverUrls: [output.cover_url],
    model: output.model,
  }));
}

async function queryZhipu(config, taskId) {
  const response = await fetch(
    `${config.baseUrl}/async-result/${encodeURIComponent(taskId)}`,
    {
      headers: config.headers,
      signal: AbortSignal.timeout(30_000),
    },
  );
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, '智谱视频任务查询失败'),
      status: response.status,
    };
  }
  const results = Array.isArray(result?.video_result)
    ? result.video_result
    : Array.isArray(result?.output?.video_result)
      ? result.output.video_result
      : [];
  return attachVideoBytes(normalizedTask({
    provider: 'zhipu',
    taskId:
      taskId ||
      (typeof result?.id === 'string'
        ? result.id
        : typeof result?.output?.id === 'string'
          ? result.output.id
          : ''),
    status: result?.task_status ?? result?.output?.task_status,
    requestId: result?.request_id,
    message: result?.message ?? result?.error?.message,
    model: result?.model,
    urls: results.map((item) => item?.url),
    coverUrls: results.map((item) => item?.cover_image_url),
  }));
}

async function queryGemini(config, taskId) {
  const response = await fetch(`${config.baseUrl}/${taskId}`, {
    headers: config.headers,
    signal: AbortSignal.timeout(30_000),
  });
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { error: text.slice(0, 500) };
  }
  if (!response.ok) {
    return {
      error: upstreamError(result, 'Gemini 视频任务查询失败'),
      status: response.status,
    };
  }
  const operationError = result?.error ?? result?.response?.error;
  const generated =
    result?.response?.generateVideoResponse?.generatedSamples ??
    result?.response?.generatedVideos ??
    [];
  const urls = Array.isArray(generated)
    ? generated
        .map((item) => item?.video?.uri ?? item?.videoUri ?? item?.uri)
        .filter((url) => typeof url === 'string' && url.length > 0)
    : [];
  const task = normalizedTask({
    provider: 'gemini',
    taskId: result?.name || taskId,
    status:
      operationError || result?.done === true
        ? operationError
          ? 'FAILED'
          : 'SUCCEEDED'
        : 'RUNNING',
    requestId:
      response.headers.get('x-goog-request-id') ??
      response.headers.get('x-request-id'),
    message: operationError?.message,
    model: result?.metadata?.model,
    urls,
  });
  if (task.status !== 'SUCCEEDED' || urls.length === 0) return task;
  try {
    return {
      ...task,
      video: await downloadVideo(urls[0], {
        'x-goog-api-key': config.headers['x-goog-api-key'],
      }),
    };
  } catch {
    return task;
  }
}

async function queryVideo({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }
  const url = new URL(request.url);
  const taskId = url.searchParams.get('taskId')?.trim() ?? '';
  if (
    taskId.length > 512 ||
    taskId.includes('..') ||
    !/^[A-Za-z0-9][A-Za-z0-9._~/-]*$/.test(taskId)
  ) {
    return jsonResponse({ error: '视频任务 ID 无效' }, 400);
  }
  let provider;
  try {
    provider = resolveVideoProvider(env, url.searchParams.get('provider'));
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }
  let configs;
  try {
    configs = providerConfigs(env, provider);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }

  const attempt = await runAcrossConfigs(
    configs,
    (config) =>
      provider === 'openai'
        ? queryOpenAi(config, taskId)
        : provider === 'qwen'
          ? queryQwen(config, taskId)
          : provider === 'gemini'
            ? queryGemini(config, taskId)
            : queryZhipu(config, taskId),
    `${providerLabel(provider)}视频任务查询超时`,
  );
  if (!attempt.result) {
    return jsonResponse(
      {
        error: attempt.lastFailure?.error ?? '视频任务查询失败',
        upstream: attempt.lastFailure?.upstream,
        ...(attempt.fallbackFrom
          ? {
              fallbackFrom: attempt.fallbackFrom,
              fallbackReason: attempt.fallbackReason,
            }
          : {}),
      },
      attempt.lastFailure?.status ?? 502,
    );
  }
  return jsonResponse({
    ...attempt.result,
    upstream: attempt.config.route,
    ...(attempt.fallbackFrom
      ? {
          fallbackFrom: attempt.fallbackFrom,
          fallbackReason: attempt.fallbackReason,
          fallbackUsed: true,
        }
      : {}),
  });
}

export function onRequestPost(context) {
  return submitVideo(context);
}

export function onRequestGet(context) {
  return queryVideo(context);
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
