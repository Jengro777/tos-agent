const maxRequestBytes = 70 * 1024 * 1024;
const maxPromptCharacters = 512;
const zhipuBaseUrl = 'https://open.bigmodel.cn/api/paas/v4';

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

function zhipuConfig(env) {
  const apiKey = env.ZHIPU_API_KEY?.trim();
  if (!apiKey) throw new Error('智谱视频生成未配置 ZHIPU_API_KEY');
  const baseUrl =
    env.ZHIPU_BASE_URL?.trim().replace(/\/+$/, '') || zhipuBaseUrl;
  return {
    baseUrl,
    headers: {
      Authorization: `Bearer ${apiKey}`,
      'Content-Type': 'application/json',
    },
  };
}

function upstreamError(payload, fallback) {
  const message =
    payload?.error?.message ?? payload?.message ?? payload?.error;
  return typeof message === 'string' ? message : fallback;
}

function normalizeStatus(value) {
  switch (value) {
    case 'SUCCESS':
    case 'SUCCEEDED':
      return 'SUCCEEDED';
    case 'FAIL':
    case 'FAILED':
      return 'FAILED';
    case 'CANCEL':
    case 'CANCELED':
      return 'CANCELED';
    case 'PROCESSING':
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
    if (new TextEncoder().encode(value).byteLength > 50 * 1024 * 1024) {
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

function normalizedTask(payload, taskId) {
  const results = Array.isArray(payload?.video_result)
    ? payload.video_result
    : Array.isArray(payload?.output?.video_result)
      ? payload.output.video_result
      : [];
  return {
    provider: 'zhipu',
    taskId:
      taskId ||
      (typeof payload?.id === 'string'
        ? payload.id
        : typeof payload?.output?.id === 'string'
          ? payload.output.id
          : ''),
    status: normalizeStatus(payload?.task_status ?? payload?.output?.task_status),
    requestId:
      typeof payload?.request_id === 'string' ? payload.request_id : null,
    message:
      typeof payload?.message === 'string'
        ? payload.message
        : typeof payload?.error?.message === 'string'
          ? payload.error.message
          : null,
    urls: results
      .map((item) => item?.url)
      .filter((url) => typeof url === 'string'),
    coverUrls: results
      .map((item) => item?.cover_image_url)
      .filter((url) => typeof url === 'string'),
  };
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
    return jsonResponse({ error: '智谱视频提示词不能超过 512 个字符' }, 400);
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

  const model =
    (typeof body.model === 'string' && body.model.trim()) ||
    env.ZHIPU_VIDEO_MODEL?.trim() ||
    'cogvideox-3';
  if (!/^[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}$/.test(model)) {
    return jsonResponse({ error: '视频模型名称无效' }, 400);
  }
  const quality =
    body.quality === 'speed' || body.quality === 'quality'
      ? body.quality
      : 'quality';
  const size =
    typeof body.size === 'string' && /^\d{3,4}x\d{3,4}$/.test(body.size)
      ? body.size
      : '1920x1080';
  const fps = Number(body.fps ?? 30);
  if (![30, 60].includes(fps)) {
    return jsonResponse({ error: '视频帧率仅支持 30 或 60' }, 400);
  }

  let config;
  try {
    config = zhipuConfig(env);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }
  const upstreamPayload = {
    model,
    prompt,
    quality,
    with_audio: body.withAudio !== false,
    size,
    fps,
    ...(imageUrls.length === 1
      ? { image_url: imageUrls[0] }
      : imageUrls.length === 2
        ? { image_url: imageUrls }
        : {}),
  };

  let response;
  try {
    response = await fetch(`${config.baseUrl}/videos/generations`, {
      method: 'POST',
      headers: config.headers,
      body: JSON.stringify(upstreamPayload),
      signal: AbortSignal.timeout(35_000),
    });
  } catch {
    return jsonResponse(
      { error: '智谱视频任务提交超时', upstream: '智谱 BigModel 直连' },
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
        error: upstreamError(result, '智谱视频任务提交失败'),
        upstream: '智谱 BigModel 直连',
      },
      response.status >= 400 && response.status < 500 ? 400 : 502,
    );
  }
  return jsonResponse({
    ...normalizedTask(result, result?.id),
    upstream: '智谱 BigModel 直连',
  });
}

async function queryVideo({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }
  const taskId = new URL(request.url).searchParams.get('taskId')?.trim() ?? '';
  if (!/^[A-Za-z0-9][A-Za-z0-9_-]{0,127}$/.test(taskId)) {
    return jsonResponse({ error: '视频任务 ID 无效' }, 400);
  }

  let config;
  try {
    config = zhipuConfig(env);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }
  let response;
  try {
    response = await fetch(
      `${config.baseUrl}/async-result/${encodeURIComponent(taskId)}`,
      {
        headers: config.headers,
        signal: AbortSignal.timeout(30_000),
      },
    );
  } catch {
    return jsonResponse(
      { error: '智谱视频任务查询超时', upstream: '智谱 BigModel 直连' },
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
        error: upstreamError(result, '智谱视频任务查询失败'),
        upstream: '智谱 BigModel 直连',
      },
      response.status >= 400 && response.status < 500 ? 400 : 502,
    );
  }
  return jsonResponse({
    ...normalizedTask(result, taskId),
    upstream: '智谱 BigModel 直连',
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
