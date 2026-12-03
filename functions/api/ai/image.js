import {
  cloudflareGatewayBaseUrl,
  cloudflareGatewayFallbackToDirect,
  cloudflareGatewayHeaders,
  cloudflareGatewayJsonHeaders,
  cloudflareGatewayRoute,
  usesCloudflareGateway,
} from './_cloudflare-gateway.js';

const maxRequestBytes = 64 * 1024;
const maxPromptCharacters = 6000;
const maxReferenceBytes = 15 * 1024 * 1024;
const maxOutputBytes = 25 * 1024 * 1024;
const bailianBaseUrl = 'https://dashscope.aliyuncs.com';
const zhipuBaseUrl = 'https://open.bigmodel.cn/api/paas/v4';
const geminiBaseUrl = 'https://generativelanguage.googleapis.com/v1beta';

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

function qwenUpstream(env, operation) {
  const directKey = env.DASHSCOPE_API_KEY?.trim();
  if (!directKey) {
    throw new Error('阿里云百炼图片生成未配置 DASHSCOPE_API_KEY');
  }
  const baseUrl =
    env.BAILIAN_BASE_URL?.trim().replace(/\/+$/, '') || bailianBaseUrl;
  return {
    url:
      operation === 'edits'
        ? `${baseUrl}/api/v1/services/aigc/multimodal-generation/generation`
        : `${baseUrl}/compatible-mode/v1/images/generations`,
    headers: {
      Authorization: `Bearer ${directKey}`,
      'Content-Type': 'application/json',
    },
    route: '阿里云百炼 · 千问直连',
  };
}

function zhipuUpstream(env, operation) {
  if (operation !== 'generations') {
    throw new Error('智谱图像生成接口不支持参考图编辑');
  }
  const directKey = env.ZHIPU_API_KEY?.trim();
  if (!directKey) {
    throw new Error('智谱图像生成未配置 ZHIPU_API_KEY');
  }
  const baseUrl =
    env.ZHIPU_BASE_URL?.trim().replace(/\/+$/, '') || zhipuBaseUrl;
  return {
    url: `${baseUrl}/images/generations`,
    headers: {
      Authorization: `Bearer ${directKey}`,
      'Content-Type': 'application/json',
    },
    route: '智谱 BigModel 直连',
  };
}

function directGeminiUpstream(env, model) {
  const directKey = env.GEMINI_API_KEY?.trim();
  if (!directKey) {
    throw new Error('Gemini 图片生成未配置 GEMINI_API_KEY');
  }
  const baseUrl =
    env.GEMINI_BASE_URL?.trim().replace(/\/+$/, '') || geminiBaseUrl;
  return {
    url:
      `${baseUrl}/models/${encodeURIComponent(model)}` +
      ':generateContent',
    headers: {
      'x-goog-api-key': directKey,
      'Content-Type': 'application/json',
    },
    route: 'Google Gemini API 直连',
    routing: 'direct',
  };
}

function gatewayGeminiUpstream(env, model) {
  return {
    url:
      `${cloudflareGatewayBaseUrl(env, 'gemini', 'v1')}/models/` +
      `${encodeURIComponent(model)}:generateContent`,
    headers: cloudflareGatewayJsonHeaders(env),
    route: cloudflareGatewayRoute(env, 'gemini'),
    routing: 'cloudflare-gateway',
  };
}

function directOpenAiUpstream(env, operation) {
  const directKey = env.OPENAI_API_KEY?.trim();
  if (directKey) {
    return {
      url: `https://api.openai.com/v1/images/${operation}`,
      headers: { Authorization: `Bearer ${directKey}` },
      route: 'OpenAI 直连',
      routing: 'direct',
    };
  }
  throw new Error('OpenAI image generation is not configured');
}

function gatewayOpenAiUpstream(env, operation) {
  return {
    url: `${cloudflareGatewayBaseUrl(env, 'openai')}/images/${operation}`,
    headers: cloudflareGatewayHeaders(env),
    route: cloudflareGatewayRoute(env, 'openai'),
    routing: 'cloudflare-gateway',
  };
}

function imageUpstreams(env, provider, operation, model) {
  if (provider === 'qwen') {
    return [{ ...qwenUpstream(env, operation), routing: 'direct' }];
  }
  if (provider === 'zhipu') {
    return [{ ...zhipuUpstream(env, operation), routing: 'direct' }];
  }
  const gatewayEnabled = usesCloudflareGateway(env, provider);
  const upstreams = [];
  let gatewayError = null;
  if (gatewayEnabled) {
    try {
      upstreams.push(
        provider === 'gemini'
          ? gatewayGeminiUpstream(env, model)
          : gatewayOpenAiUpstream(env, operation),
      );
    } catch (error) {
      gatewayError = error;
    }
  }
  if (!gatewayEnabled || cloudflareGatewayFallbackToDirect(env)) {
    try {
      upstreams.push(
        provider === 'gemini'
          ? directGeminiUpstream(env, model)
          : directOpenAiUpstream(env, operation),
      );
    } catch (error) {
      if (upstreams.length === 0) throw gatewayError ?? error;
    }
  }
  return upstreams;
}

function resolveImageProvider(env, requestedProvider) {
  const requested =
    typeof requestedProvider === 'string'
      ? requestedProvider.trim().toLowerCase()
      : '';
  if (requested) {
    if (!['openai', 'qwen', 'zhipu', 'gemini'].includes(requested)) {
      throw new Error('不支持的图片生成服务商');
    }
    return requested;
  }
  const configured = env.AI_IMAGE_PROVIDER?.trim().toLowerCase();
  if (configured) {
    if (!['openai', 'qwen', 'zhipu', 'gemini'].includes(configured)) {
      throw new Error('AI_IMAGE_PROVIDER 配置无效');
    }
    return configured;
  }
  if (env.DASHSCOPE_API_KEY?.trim()) return 'qwen';
  if (env.ZHIPU_API_KEY?.trim()) return 'zhipu';
  if (
    env.GEMINI_API_KEY?.trim() ||
    usesCloudflareGateway(env, 'gemini')
  ) {
    return 'gemini';
  }
  if (
    env.OPENAI_API_KEY?.trim() ||
    usesCloudflareGateway(env, 'openai')
  ) {
    return 'openai';
  }
  return 'openai';
}

async function readJson(request) {
  const contentLength = Number(request.headers.get('Content-Length') ?? 0);
  if (contentLength > maxRequestBytes) throw new Error('REQUEST_TOO_LARGE');
  const text = await request.text();
  if (new TextEncoder().encode(text).byteLength > maxRequestBytes) {
    throw new Error('REQUEST_TOO_LARGE');
  }
  return JSON.parse(text);
}

function httpsImageUrl(value) {
  if (typeof value !== 'string' || value.trim().length === 0) return null;
  let url;
  try {
    url = new URL(value);
  } catch {
    throw new Error('参考图片地址无效');
  }
  if (
    url.protocol !== 'https:' ||
    url.username ||
    url.password ||
    !url.hostname
  ) {
    throw new Error('参考图片必须使用 HTTPS 地址');
  }
  return url;
}

async function referenceBlob(url) {
  let response;
  try {
    response = await fetch(url, {
      headers: { Accept: 'image/png,image/jpeg,image/webp' },
      signal: AbortSignal.timeout(20_000),
    });
  } catch {
    throw new Error('无法读取参考图片');
  }
  if (!response.ok) throw new Error('无法读取参考图片');
  const declaredLength = Number(response.headers.get('Content-Length') ?? 0);
  if (declaredLength > maxReferenceBytes) throw new Error('参考图片过大');
  const mimeType = (response.headers.get('Content-Type') ?? '')
    .split(';')[0]
    .trim()
    .toLowerCase();
  if (!['image/png', 'image/jpeg', 'image/webp'].includes(mimeType)) {
    throw new Error('参考图片仅支持 PNG、JPEG 或 WebP');
  }
  const bytes = await response.arrayBuffer();
  if (bytes.byteLength > maxReferenceBytes) throw new Error('参考图片过大');
  return { blob: new Blob([bytes], { type: mimeType }), mimeType };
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

function upstreamErrorMessage(result, fallback) {
  const message = result?.error?.message ?? result?.message ?? result?.error;
  if (typeof message !== 'string') return fallback;
  if (
    result?.error?.code === 'unsupported_country_region_territory' ||
    /country, region, or territory not supported/i.test(message)
  ) {
    return 'OpenAI 当前服务出口地区不受支持，请切换受支持地区的中转出口或模型';
  }
  return message;
}

async function resultImage(result) {
  const geminiParts = Array.isArray(result?.candidates)
    ? result.candidates.flatMap(
        (candidate) => candidate?.content?.parts ?? [],
      )
    : [];
  const geminiImage = geminiParts.find((part) => {
    const inline = part?.inlineData ?? part?.inline_data;
    const mimeType = inline?.mimeType ?? inline?.mime_type;
    return (
      typeof inline?.data === 'string' &&
      typeof mimeType === 'string' &&
      mimeType.startsWith('image/')
    );
  });
  if (geminiImage) {
    const inline = geminiImage.inlineData ?? geminiImage.inline_data;
    return {
      base64: inline.data,
      mimeType: inline.mimeType ?? inline.mime_type,
      revisedPrompt: null,
    };
  }
  const choices = result?.output?.choices;
  const contentImages = Array.isArray(choices)
    ? choices
        .flatMap((choice) => choice?.message?.content ?? [])
        .filter((part) => typeof part?.image === 'string')
    : [];
  const images =
    Array.isArray(result?.data) && result.data.length > 0
      ? result.data
      : contentImages.length > 0
      ? contentImages
      : [];
  if (images.length === 0) {
    throw new Error('AI 图片服务未返回图片');
  }
  const image = images[0];
  if (typeof image?.b64_json === 'string' && image.b64_json.length > 0) {
    return {
      base64: image.b64_json,
      mimeType: 'image/png',
      revisedPrompt:
        typeof image.revised_prompt === 'string' ? image.revised_prompt : null,
    };
  }
  if (typeof image?.image === 'string' && image.image.startsWith('data:')) {
    const match = /^data:([^;,]+);base64,(.+)$/s.exec(image.image);
    if (!match) throw new Error('AI 图片服务返回了无效的 Base64 数据');
    return {
      base64: match[2],
      mimeType: match[1],
      revisedPrompt: null,
    };
  }
  if (typeof image?.image === 'string') {
    image.url = image.image;
  }
  if (typeof image?.url === 'string') {
    let response;
    try {
      response = await fetch(image.url, {
        signal: AbortSignal.timeout(30_000),
      });
    } catch {
      throw new Error('无法下载 AI 生成图片');
    }
    if (!response.ok) throw new Error('无法下载 AI 生成图片');
    const bytes = await response.arrayBuffer();
    if (bytes.byteLength > maxOutputBytes) throw new Error('AI 生成图片过大');
    const bytesBase64 = bytesToBase64(new Uint8Array(bytes));
    return {
      base64: bytesBase64,
      mimeType:
        (response.headers.get('Content-Type') ?? 'image/png')
          .split(';')[0]
          .trim(),
      revisedPrompt:
        typeof image.revised_prompt === 'string' ? image.revised_prompt : null,
    };
  }
  throw new Error('AI 图片服务未返回可读取图片');
}

async function generateImage({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }
  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  let body;
  try {
    body = await readJson(request);
  } catch (error) {
    if (error.message === 'REQUEST_TOO_LARGE') {
      return jsonResponse({ error: 'AI 图片请求内容过大' }, 413);
    }
    return jsonResponse({ error: 'AI 图片请求格式无效' }, 400);
  }
  const prompt = typeof body.prompt === 'string' ? body.prompt.trim() : '';
  if (!prompt) return jsonResponse({ error: '必须是规格图片生成提示词' }, 400);
  if (prompt.length > maxPromptCharacters) {
    return jsonResponse({ error: '规格图片生成提示词过长' }, 400);
  }

  let referenceUrl = null;
  try {
    referenceUrl = httpsImageUrl(body.referenceImageUrl);
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }

  let provider;
  try {
    provider = resolveImageProvider(env, body.provider);
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }
  if (provider === 'zhipu' && prompt.length > 1000) {
    return jsonResponse({ error: '智谱图片生成提示词不能超过 1000 个字符' }, 400);
  }
  if (provider === 'zhipu' && referenceUrl) {
    return jsonResponse(
      { error: '智谱图像生成当前仅支持文生图，不支持参考图编辑' },
      400,
    );
  }
  const model =
    (typeof body.model === 'string' && body.model.trim()) ||
    (provider === 'qwen'
      ? env.QWEN_IMAGE_MODEL?.trim() || 'qwen-image-3.0-pro'
      : provider === 'zhipu'
        ? env.ZHIPU_IMAGE_MODEL?.trim() || 'glm-image'
        : provider === 'gemini'
          ? env.GEMINI_IMAGE_MODEL?.trim() || 'gemini-3.1-flash-image'
          : env.OPENAI_IMAGE_MODEL?.trim() || 'gpt-image-2');
  if (!/^[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}$/.test(model)) {
    return jsonResponse({ error: '图片模型名称无效' }, 400);
  }
  const operation = referenceUrl ? 'edits' : 'generations';
  let upstreams;
  try {
    upstreams = imageUpstreams(env, provider, operation, model);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }

  let requestBody;
  if (provider === 'qwen') {
    const supportsInlineBase64 = /^qwen-image-3\.0(?:-pro)?$/.test(model);
    requestBody = JSON.stringify(
      referenceUrl
        ? {
            model,
            input: {
              messages: [
                {
                  role: 'user',
                  content: [
                    { image: referenceUrl.toString() },
                    { text: prompt },
                  ],
                },
              ],
            },
            parameters: {
              n: 1,
              size: '1024*1024',
              prompt_extend: true,
              watermark: false,
              ...(supportsInlineBase64
                ? { response_format: 'b64_json' }
                : {}),
            },
          }
        : {
            model,
            prompt,
            n: 1,
            size: '1024x1024',
            prompt_extend: true,
            watermark: false,
            ...(supportsInlineBase64
              ? { response_format: 'b64_json' }
              : {}),
          },
    );
  } else if (provider === 'zhipu') {
    requestBody = JSON.stringify({
      model,
      prompt,
      size: '1280x1280',
      quality: 'hd',
      watermark_enabled:
        env.ZHIPU_IMAGE_WATERMARK_ENABLED?.trim().toLowerCase() === 'true',
    });
  } else if (provider === 'gemini') {
    const parts = [{ text: prompt }];
    if (referenceUrl) {
      let reference;
      try {
        reference = await referenceBlob(referenceUrl);
      } catch (error) {
        return jsonResponse({ error: error.message }, 400);
      }
      const bytes = new Uint8Array(await reference.blob.arrayBuffer());
      parts.push({
        inline_data: {
          mime_type: reference.mimeType,
          data: bytesToBase64(bytes),
        },
      });
    }
    requestBody = JSON.stringify({
      contents: [{ parts }],
      generationConfig: {
        responseModalities: ['TEXT', 'IMAGE'],
      },
    });
  } else if (referenceUrl) {
    let reference;
    try {
      reference = await referenceBlob(referenceUrl);
    } catch (error) {
      return jsonResponse({ error: error.message }, 400);
    }
    const form = new FormData();
    const extension = reference.mimeType === 'image/jpeg' ? 'jpg' : 'png';
    form.append(
      'image[]',
      reference.blob,
      `product-reference.${extension}`,
    );
    form.append('model', model);
    form.append('prompt', prompt);
    form.append('n', '1');
    form.append('size', '1024x1024');
    form.append('quality', 'medium');
    requestBody = form;
  } else {
    requestBody = JSON.stringify({
      model,
      prompt,
      n: 1,
      size: '1024x1024',
      quality: 'medium',
    });
  }

  let fallbackFrom = null;
  let fallbackReason = null;
  let lastFailure = null;
  for (const upstream of upstreams) {
    const headers = {
      ...upstream.headers,
      ...(provider === 'openai' && referenceUrl
        ? {}
        : { 'Content-Type': 'application/json' }),
    };
    let response;
    try {
      response = await fetch(upstream.url, {
        method: 'POST',
        headers,
        body: requestBody,
        signal: AbortSignal.timeout(
          provider === 'qwen'
            ? 600_000
            : provider === 'zhipu' || provider === 'gemini'
              ? 180_000
              : 110_000,
        ),
      });
    } catch {
      lastFailure = {
        error: 'AI 图片服务连接超时，请稍后重试',
        status: 504,
        upstream: upstream.route,
      };
      if (upstream.routing === 'cloudflare-gateway') {
        fallbackFrom = upstream.route;
        fallbackReason = lastFailure.error;
      }
      continue;
    }

    const text = await response.text();
    let result;
    try {
      result = JSON.parse(text);
    } catch {
      result = { error: text.slice(0, 500) };
    }
    if (!response.ok) {
      lastFailure = {
        error: upstreamErrorMessage(result, 'AI 图片生成失败'),
        status: response.status >= 400 && response.status < 500 ? 400 : 502,
        upstream: upstream.route,
      };
      if (upstream.routing === 'cloudflare-gateway') {
        fallbackFrom = upstream.route;
        fallbackReason = lastFailure.error;
      }
      continue;
    }

    try {
      const image = await resultImage(result);
      return jsonResponse({
        model,
        provider,
        upstream: upstream.route,
        ...(fallbackFrom
          ? { fallbackFrom, fallbackReason, fallbackUsed: true }
          : {}),
        requestId:
          response.headers.get('x-request-id') ??
          response.headers.get('x-goog-request-id'),
        image,
      });
    } catch (error) {
      lastFailure = {
        error: error.message,
        status: 502,
        upstream: upstream.route,
      };
      if (upstream.routing === 'cloudflare-gateway') {
        fallbackFrom = upstream.route;
        fallbackReason = lastFailure.error;
      }
    }
  }

  return jsonResponse(
    {
      error: lastFailure?.error ?? 'AI 图片生成失败',
      upstream: lastFailure?.upstream,
      ...(fallbackFrom ? { fallbackFrom, fallbackReason } : {}),
    },
    lastFailure?.status ?? 502,
  );
}

export function onRequestPost(context) {
  return generateImage(context);
}

export function onRequestOptions() {
  return new Response(null, {
    status: 204,
    headers: {
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Origin': '*',
    },
  });
}
