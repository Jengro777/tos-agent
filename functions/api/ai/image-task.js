const maxRequestBytes = 64 * 1024;
const maxPromptCharacters = 6000;
const maxOutputBytes = 25 * 1024 * 1024;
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

function qwenConfig(env) {
  const apiKey = env.DASHSCOPE_API_KEY?.trim();
  if (!apiKey) throw new Error('未配置 DASHSCOPE_API_KEY');
  const baseUrl =
    env.BAILIAN_BASE_URL?.trim().replace(/\/+$/, '') || bailianBaseUrl;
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
    payload?.error?.message ??
    payload?.output?.message ??
    payload?.message ??
    payload?.error;
  return typeof message === 'string' ? message : fallback;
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

async function imageFromUrl(url) {
  let response;
  try {
    response = await fetch(url, { signal: AbortSignal.timeout(30_000) });
  } catch {
    throw new Error('无法下载百炼生成图片');
  }
  if (!response.ok) throw new Error('无法下载百炼生成图片');
  const bytes = await response.arrayBuffer();
  if (bytes.byteLength > maxOutputBytes) throw new Error('百炼生成图片过大');
  return {
    base64: bytesToBase64(new Uint8Array(bytes)),
    mimeType:
      (response.headers.get('Content-Type') ?? 'image/png')
        .split(';')[0]
        .trim(),
  };
}

async function normalizedTask(result) {
  const output = result?.output ?? {};
  const taskId = typeof output.task_id === 'string' ? output.task_id : '';
  const status = typeof output.task_status === 'string'
    ? output.task_status
    : 'UNKNOWN';
  const results = Array.isArray(output.results) ? output.results : [];
  const firstUrl = results.find((item) => typeof item?.url === 'string')?.url;
  const response = {
    provider: 'qwen',
    taskId,
    status,
    requestId: result?.request_id ?? null,
    createdAt: output.submit_time ?? null,
    completedAt: output.end_time ?? null,
    urls: results
      .map((item) => item?.url)
      .filter((url) => typeof url === 'string'),
    message:
      typeof output.message === 'string' ? output.message : null,
  };
  if (status === 'SUCCEEDED' && firstUrl) {
    const image = await imageFromUrl(firstUrl);
    return {
      ...response,
      image: {
        ...image,
        revisedPrompt:
          typeof results.find((item) => item?.url === firstUrl)?.actual_prompt ===
          'string'
            ? results.find((item) => item?.url === firstUrl).actual_prompt
            : null,
      },
    };
  }
  return response;
}

async function submitTask({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  const contentLength = Number(request.headers.get('Content-Length') ?? 0);
  if (contentLength > maxRequestBytes) {
    return jsonResponse({ error: 'AI 图片任务请求内容过大' }, 413);
  }
  let body;
  try {
    const text = await request.text();
    if (new TextEncoder().encode(text).byteLength > maxRequestBytes) {
      return jsonResponse({ error: 'AI 图片任务请求内容过大' }, 413);
    }
    body = JSON.parse(text);
  } catch {
    return jsonResponse({ error: 'AI 图片任务请求格式无效' }, 400);
  }

  const prompt = typeof body?.prompt === 'string' ? body.prompt.trim() : '';
  if (!prompt) return jsonResponse({ error: '必须是图片生成提示词' }, 400);
  if (prompt.length > maxPromptCharacters) {
    return jsonResponse({ error: '图片生成提示词过长' }, 400);
  }
  if (body?.referenceImageUrl) {
    return jsonResponse(
      { error: '异步文生图不支持参考图；图像编辑请使用 /api/ai/image' },
      400,
    );
  }
  const model =
    (typeof body?.model === 'string' && body.model.trim()) ||
    env.QWEN_IMAGE_MODEL?.trim() ||
    'qwen-image-3.0-pro';
  if (!/^[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}$/.test(model)) {
    return jsonResponse({ error: '图片模型名称无效' }, 400);
  }
  const size =
    typeof body?.size === 'string' && /^\d{3,4}\*\d{3,4}$/.test(body.size)
      ? body.size
      : '1024*1024';
  const n = Number(body?.n ?? 1);
  if (!Number.isInteger(n) || n < 1 || n > 6) {
    return jsonResponse({ error: 'n 必须是 1 到 6 的整数' }, 400);
  }

  let config;
  try {
    config = qwenConfig(env);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }

  let response;
  try {
    response = await fetch(
      `${config.baseUrl}/api/v1/services/aigc/image-generation/generation`,
      {
        method: 'POST',
        headers: {
          ...config.headers,
          'X-DashScope-Async': 'enable',
        },
        body: JSON.stringify({
          model,
          input: {
            messages: [
              {
                role: 'user',
                content: [{ text: prompt }],
              },
            ],
          },
          parameters: {
            size,
            n,
            prompt_extend: true,
            watermark: false,
          },
        }),
        signal: AbortSignal.timeout(30_000),
      },
    );
  } catch {
    return jsonResponse(
      { error: '百炼图片任务提交超时', upstream: '阿里云百炼 · 千问直连' },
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
        error: upstreamError(result, '百炼图片任务提交失败'),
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
    taskId: result?.output?.task_id ?? null,
    status: result?.output?.task_status ?? 'PENDING',
  });
}

async function queryTask({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }
  const taskId = new URL(request.url).searchParams.get('taskId')?.trim() ?? '';
  if (!/^[A-Za-z0-9][A-Za-z0-9_-]{0,127}$/.test(taskId)) {
    return jsonResponse({ error: 'taskId 无效' }, 400);
  }

  let config;
  try {
    config = qwenConfig(env);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }
  let response;
  try {
    response = await fetch(
      `${config.baseUrl}/api/v1/tasks/${encodeURIComponent(taskId)}`,
      {
        headers: config.headers,
        signal: AbortSignal.timeout(30_000),
      },
    );
  } catch {
    return jsonResponse(
      { error: '百炼图片任务查询超时', upstream: '阿里云百炼 · 千问直连' },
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
        error: upstreamError(result, '百炼图片任务查询失败'),
        upstream: '阿里云百炼 · 千问直连',
      },
      response.status >= 400 && response.status < 500 ? 400 : 502,
    );
  }
  try {
    return jsonResponse(await normalizedTask(result));
  } catch (error) {
    return jsonResponse({ error: error.message }, 502);
  }
}

export function onRequestPost(context) {
  return submitTask(context);
}

export function onRequestGet(context) {
  return queryTask(context);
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
