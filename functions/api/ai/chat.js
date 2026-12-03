import {
  cloudflareGatewayBaseUrl,
  cloudflareGatewayFallbackToDirect,
  cloudflareGatewayJsonHeaders,
  cloudflareGatewayRoute,
  usesCloudflareGateway,
} from './_cloudflare-gateway.js';

const maxRequestBytes = 12 * 1024 * 1024;
const defaultMaxPromptCharacters = 200_000;
const maxContentParts = 10_000;
const bailianBaseUrl = 'https://dashscope.aliyuncs.com';
const zhipuBaseUrl = 'https://open.bigmodel.cn/api/paas/v4';
const geminiBaseUrl = 'https://generativelanguage.googleapis.com/v1beta';

function inputLimits(provider) {
  switch (provider) {
    case 'openai':
      return { images: 1500, videos: 0, promptCharacters: 1_000_000 };
    case 'qwen':
      // Qwen allows more URL images, but Base64 uploads are capped separately.
      return { images: 250, videos: 0, promptCharacters: 1_000_000 };
    case 'deepseek':
      return { images: 20, videos: 4, promptCharacters: 200_000 };
    case 'zhipu':
      return { images: 20, videos: 4, promptCharacters: 1_000_000 };
    case 'gemini':
      return { images: 3600, videos: 4, promptCharacters: 1_000_000 };
    default:
      return {
        images: 0,
        videos: 0,
        promptCharacters: defaultMaxPromptCharacters,
      };
  }
}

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

function clampInteger(value, minimum, maximum, fallback) {
  const number = Number(value);
  if (!Number.isFinite(number)) return fallback;
  return Math.min(maximum, Math.max(minimum, Math.trunc(number)));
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

function gatewayUpstreamConfig(env, provider, model) {
  const baseUrl = cloudflareGatewayBaseUrl(
    env,
    provider,
    provider === 'gemini' ? 'v1' : '',
  );
  return {
    url:
      provider === 'openai'
        ? `${baseUrl}/responses`
        : provider === 'deepseek'
          ? `${baseUrl}/chat/completions`
          : `${baseUrl}/models/${encodeURIComponent(model)}:generateContent`,
    headers: cloudflareGatewayJsonHeaders(env),
    route: cloudflareGatewayRoute(env, provider),
    routing: 'cloudflare-gateway',
  };
}

function directUpstreamConfig(env, provider, model) {
  if (provider === 'gemini') {
    const directKey = env.GEMINI_API_KEY?.trim();
    if (!directKey) {
      throw new Error('Gemini 模型未配置 GEMINI_API_KEY');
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
  if (provider === 'zhipu') {
    const directKey = env.ZHIPU_API_KEY?.trim();
    if (!directKey) {
      throw new Error('智谱模型未配置 ZHIPU_API_KEY');
    }
    const baseUrl =
      env.ZHIPU_BASE_URL?.trim().replace(/\/+$/, '') || zhipuBaseUrl;
    return {
      url: `${baseUrl}/chat/completions`,
      headers: {
        Authorization: `Bearer ${directKey}`,
        'Content-Type': 'application/json',
      },
      route: '智谱 BigModel 直连',
      routing: 'direct',
    };
  }
  if (provider === 'qwen') {
    const directKey = env.DASHSCOPE_API_KEY?.trim();
    if (!directKey) throw new Error('千问模型未配置 DASHSCOPE_API_KEY');
    const baseUrl =
      env.BAILIAN_BASE_URL?.trim().replace(/\/+$/, '') || bailianBaseUrl;
    return {
      url: `${baseUrl}/compatible-mode/v1/responses`,
      headers: {
        Authorization: `Bearer ${directKey}`,
        'Content-Type': 'application/json',
      },
      route: '阿里云百炼 · 千问直连',
      routing: 'direct',
    };
  }
  if (provider === 'openai') {
    const directKey = env.OPENAI_API_KEY?.trim();
    if (!directKey) throw new Error('OpenAI 模型未配置 OPENAI_API_KEY');
    return {
      url: 'https://api.openai.com/v1/responses',
      headers: {
        Authorization: `Bearer ${directKey}`,
        'Content-Type': 'application/json',
      },
      route: 'OpenAI 直连',
      routing: 'direct',
    };
  }
  if (provider === 'deepseek') {
    const directKey = env.DEEPSEEK_API_KEY?.trim();
    if (!directKey) throw new Error('DeepSeek 模型未配置 DEEPSEEK_API_KEY');
    return {
      url: 'https://api.deepseek.com/chat/completions',
      headers: {
        Authorization: `Bearer ${directKey}`,
        'Content-Type': 'application/json',
      },
      route: 'DeepSeek 直连',
      routing: 'direct',
    };
  }

  throw new Error(`${provider} provider credentials are not configured`);
}

function upstreamConfigs(env, provider, model) {
  const gatewayEnabled = usesCloudflareGateway(env, provider);
  const configs = [];
  let gatewayError = null;
  if (gatewayEnabled) {
    try {
      configs.push(gatewayUpstreamConfig(env, provider, model));
    } catch (error) {
      gatewayError = error;
    }
  }
  if (!gatewayEnabled || cloudflareGatewayFallbackToDirect(env)) {
    try {
      configs.push(directUpstreamConfig(env, provider, model));
    } catch (error) {
      if (configs.length === 0) throw gatewayError ?? error;
    }
  }
  return configs;
}

function resolveModel(env, provider, requestedModel) {
  let model = typeof requestedModel === 'string'
    ? requestedModel.trim()
    : '';
  if (provider === 'gemini' && model.startsWith('models/')) {
    model = model.slice('models/'.length);
  }
  if (!/^[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}$/.test(model)) {
    throw new Error('Invalid model identifier');
  }
  return model;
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

function openAiInput(input, instructions, limits) {
  let totalCharacters = instructions.length;
  if (typeof input === 'string') {
    totalCharacters += input.length;
    if (totalCharacters > limits.promptCharacters) {
      throw new Error('AI 文本素材超过模型输入上限，请精简后重试');
    }
    return input;
  }
  if (!Array.isArray(input) || input.length === 0 || input.length > 30) {
    throw new Error('OpenAI payload requires text or input messages');
  }
  let imageCount = 0;
  const messages = input.map((message) => {
    if (
      !isPlainObject(message) ||
      !['user', 'assistant'].includes(message.role) ||
      !Array.isArray(message.content) ||
      message.content.length === 0 ||
      message.content.length > maxContentParts
    ) {
      throw new Error('Invalid OpenAI input message');
    }
    const content = message.content.flatMap((part) => {
      if (!isPlainObject(part)) throw new Error('Invalid OpenAI input content');
      if (part.type === 'input_text' && typeof part.text === 'string') {
        totalCharacters += part.text.length;
        return [{ type: 'input_text', text: part.text }];
      }
      if (part.type !== 'input_image' || typeof part.image_url !== 'string') {
        throw new Error('Invalid OpenAI input content');
      }
      if (imageCount >= limits.images) return [];
      imageCount += 1;
      const url = part.image_url;
      if (url.startsWith('data:')) {
        const match = /^data:image\/(?:png|jpeg|webp|gif);base64,([A-Za-z0-9+/]+={0,2})$/.exec(url);
        if (!match || match[1].length % 4 !== 0) {
          throw new Error('Invalid OpenAI image data URL');
        }
      } else {
        let parsed;
        try {
          parsed = new URL(url);
        } catch {
          throw new Error('Invalid OpenAI image URL');
        }
        if (parsed.protocol !== 'https:' || parsed.username || parsed.password) {
          throw new Error('OpenAI image URL must use HTTPS');
        }
      }
      const image = { type: 'input_image', image_url: url };
      if (part.detail !== undefined) {
        if (!['auto', 'low', 'high'].includes(part.detail)) {
          throw new Error('Invalid OpenAI image detail');
        }
        image.detail = part.detail;
      }
      return [image];
    });
    return { role: message.role, content };
  });
  if (totalCharacters > limits.promptCharacters) {
    throw new Error('AI 文本素材超过模型输入上限，请精简后重试');
  }
  return messages;
}

function openAiPayload(payload, model, maxOutputTokens, limits) {
  const instructions = payload.instructions;
  if (instructions !== undefined && typeof instructions !== 'string') {
    throw new Error('OpenAI payload requires string instructions');
  }
  const normalizedInstructions = instructions ?? '';
  const input = openAiInput(payload.input, normalizedInstructions, limits);

  const result = {
    model,
    input,
    max_output_tokens: maxOutputTokens,
  };
  if (normalizedInstructions) result.instructions = normalizedInstructions;
  if (isPlainObject(payload.text)) {
    result.text = payload.text;
  }
  if (typeof payload.previous_response_id === 'string') {
    if (
      payload.previous_response_id.length > 256 ||
      !/^[A-Za-z0-9_-]+$/.test(payload.previous_response_id)
    ) {
      throw new Error('Invalid previous_response_id');
    }
    result.previous_response_id = payload.previous_response_id;
  }
  if (typeof payload.store === 'boolean') result.store = payload.store;
  if (isPlainObject(payload.reasoning)) {
    const effort = payload.reasoning.effort;
    if (!['none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'].includes(effort)) {
      throw new Error('Invalid reasoning effort');
    }
    result.reasoning = { effort };
  }
  if (payload.temperature !== undefined) {
    const temperature = Number(payload.temperature);
    if (!Number.isFinite(temperature) || temperature < 0 || temperature >= 2) {
      throw new Error('Invalid temperature');
    }
    result.temperature = temperature;
  }
  if (payload.top_p !== undefined) {
    const topP = Number(payload.top_p);
    if (!Number.isFinite(topP) || topP <= 0 || topP > 1) {
      throw new Error('Invalid top_p');
    }
    result.top_p = topP;
  }
  return result;
}

function imageFormatFromBytes(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.length < 4) return '';
  if (
    bytes.length >= 3 &&
    bytes[0] === 0xff &&
    bytes[1] === 0xd8 &&
    bytes[2] === 0xff
  ) {
    return 'jpeg';
  }
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return 'png';
  }
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return 'webp';
  }
  return '';
}

function supportedResponseImageFormat(format) {
  return ['jpeg', 'png', 'webp'].includes(format);
}

function dataUrlImageIsSupported(value) {
  const match = /^data:image\/(?:png|jpeg|webp|gif);base64,([A-Za-z0-9+/]+={0,2})$/.exec(
    value,
  );
  if (!match) return false;
  try {
    const prefix = match[1].slice(0, 16);
    const bytes = Uint8Array.from(atob(prefix), (character) =>
      character.charCodeAt(0),
    );
    return supportedResponseImageFormat(imageFormatFromBytes(bytes));
  } catch {
    return false;
  }
}

async function remoteImageIsSupported(value) {
  try {
    const response = await fetch(value, {
      method: 'GET',
      redirect: 'follow',
      headers: { Accept: 'image/*' },
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok || !response.body) return false;
    const reader = response.body.getReader();
    const first = await reader.read();
    await reader.cancel();
    return supportedResponseImageFormat(imageFormatFromBytes(first.value));
  } catch {
    return false;
  }
}

async function removeUnsupportedResponseImages(input) {
  if (!Array.isArray(input)) return { input, filteredImageCount: 0 };
  const inspected = new Map();
  let filteredImageCount = 0;
  const messages = [];
  for (const message of input) {
    const content = [];
    for (const part of message.content) {
      if (part.type !== 'input_image') {
        content.push(part);
        continue;
      }
      const value = part.image_url;
      let supported;
      if (value.startsWith('data:')) {
        supported = dataUrlImageIsSupported(value);
      } else {
        if (!inspected.has(value)) {
          inspected.set(value, remoteImageIsSupported(value));
        }
        supported = await inspected.get(value);
      }
      if (supported) {
        content.push(part);
      } else {
        filteredImageCount += 1;
      }
    }
    if (content.length > 0) messages.push({ ...message, content });
  }
  return { input: messages, filteredImageCount };
}

function geminiContentPart(part, counters, limits) {
  if (!isPlainObject(part)) throw new Error('Invalid Gemini content part');
  if (typeof part.text === 'string') {
    counters.characters += part.text.length;
    return { text: part.text };
  }
  if (isPlainObject(part.inline_data)) {
    const mimeType =
      typeof part.inline_data.mime_type === 'string'
        ? part.inline_data.mime_type.trim().toLowerCase()
        : '';
    const data =
      typeof part.inline_data.data === 'string'
        ? part.inline_data.data
        : '';
    if (
      !['image/png', 'image/jpeg', 'image/webp', 'image/heic', 'image/heif'].includes(
        mimeType,
      ) ||
      !/^[A-Za-z0-9+/]+={0,2}$/.test(data) ||
      data.length % 4 !== 0
    ) {
      throw new Error('Invalid Gemini inline image');
    }
    if (counters.images >= limits.images) return null;
    counters.images += 1;
    return {
      inline_data: {
        mime_type: mimeType,
        data,
      },
    };
  }
  if (isPlainObject(part.file_data)) {
    const mimeType =
      typeof part.file_data.mime_type === 'string'
        ? part.file_data.mime_type.trim().toLowerCase()
        : '';
    const fileUri =
      typeof part.file_data.file_uri === 'string'
        ? part.file_data.file_uri.trim()
        : '';
    let parsed;
    try {
      parsed = new URL(fileUri);
    } catch {
      throw new Error('Invalid Gemini file URL');
    }
    const isImage = [
      'image/png',
      'image/jpeg',
      'image/webp',
      'image/heic',
      'image/heif',
    ].includes(mimeType);
    const isVideo = [
      'video/mp4',
      'video/webm',
      'video/quicktime',
      'video/x-matroska',
    ].includes(mimeType);
    if (
      (!isImage && !isVideo) ||
      parsed.protocol !== 'https:' ||
      parsed.username ||
      parsed.password ||
      fileUri.length > 4096
    ) {
      throw new Error('Invalid Gemini file URL');
    }
    if (isImage) {
      if (counters.images >= limits.images) return null;
      counters.images += 1;
    } else {
      if (counters.videos >= limits.videos) return null;
      counters.videos += 1;
    }
    return {
      file_data: {
        mime_type: mimeType,
        file_uri: fileUri,
      },
    };
  }
  throw new Error('Invalid Gemini content part');
}

function geminiPayload(payload, maxOutputTokens, limits) {
  if (
    !Array.isArray(payload.contents) ||
    payload.contents.length === 0 ||
    payload.contents.length > 30
  ) {
    throw new Error('Gemini payload requires contents');
  }
  const counters = { characters: 0, images: 0, videos: 0 };
  const contents = payload.contents.map((content) => {
    if (
      !isPlainObject(content) ||
      !['user', 'model'].includes(content.role) ||
      !Array.isArray(content.parts) ||
      content.parts.length === 0 ||
      content.parts.length > maxContentParts
    ) {
      throw new Error('Invalid Gemini content');
    }
    return {
      role: content.role,
      parts: content.parts
        .map((part) => geminiContentPart(part, counters, limits))
        .filter((part) => part !== null),
    };
  });

  let systemInstruction;
  if (payload.system_instruction !== undefined) {
    if (
      !isPlainObject(payload.system_instruction) ||
      !Array.isArray(payload.system_instruction.parts) ||
      payload.system_instruction.parts.length === 0 ||
      payload.system_instruction.parts.length > 100
    ) {
      throw new Error('Invalid Gemini system instruction');
    }
    systemInstruction = {
      parts: payload.system_instruction.parts.map((part) => {
        if (!isPlainObject(part) || typeof part.text !== 'string') {
          throw new Error('Invalid Gemini system instruction');
        }
        counters.characters += part.text.length;
        return { text: part.text };
      }),
    };
  }
  if (counters.characters > limits.promptCharacters) {
    throw new Error('AI 文本素材超过模型输入上限，请精简后重试');
  }

  const generationConfig = { maxOutputTokens };
  const source =
    payload.generation_config ?? payload.generationConfig;
  if (source !== undefined) {
    if (!isPlainObject(source)) {
      throw new Error('Invalid Gemini generation config');
    }
    if (source.response_mime_type !== undefined) {
      if (source.response_mime_type !== 'application/json') {
        throw new Error('Invalid Gemini response MIME type');
      }
      generationConfig.responseMimeType = 'application/json';
    }
    if (source.response_json_schema !== undefined) {
      if (!isPlainObject(source.response_json_schema)) {
        throw new Error('Invalid Gemini response schema');
      }
      generationConfig.responseJsonSchema = source.response_json_schema;
    }
    if (source.temperature !== undefined) {
      const temperature = Number(source.temperature);
      if (!Number.isFinite(temperature) || temperature < 0 || temperature > 2) {
        throw new Error('Invalid Gemini temperature');
      }
      generationConfig.temperature = temperature;
    }
    if (source.top_p !== undefined) {
      const topP = Number(source.top_p);
      if (!Number.isFinite(topP) || topP <= 0 || topP > 1) {
        throw new Error('Invalid Gemini top_p');
      }
      generationConfig.topP = topP;
    }
  }

  return {
    contents,
    ...(systemInstruction ? { systemInstruction } : {}),
    generationConfig,
  };
}

function deepSeekMediaUrl(value, kind) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new Error(`Invalid DeepSeek ${kind} URL`);
  }
  if (value.startsWith('data:')) {
    if (
      kind !== 'image' ||
      !/^data:image\/(?:png|jpeg|webp|gif);base64,[A-Za-z0-9+/]+={0,2}$/.test(
        value,
      )
    ) {
      throw new Error('Invalid DeepSeek image data URL');
    }
    return value;
  }
  let parsed;
  try {
    parsed = new URL(value);
  } catch {
    throw new Error(`Invalid DeepSeek ${kind} URL`);
  }
  if (
    parsed.protocol !== 'https:' ||
    parsed.username ||
    parsed.password ||
    value.length > 8192
  ) {
    throw new Error(`DeepSeek ${kind} URL must use HTTPS`);
  }
  return value;
}

function deepSeekPayload(payload, model, maxOutputTokens, limits) {
  if (!Array.isArray(payload.messages) || payload.messages.length === 0) {
    throw new Error('DeepSeek payload requires messages');
  }
  let totalCharacters = 0;
  let imageCount = 0;
  let videoCount = 0;
  const messages = payload.messages.slice(0, 30).map((message) => {
    if (!isPlainObject(message)) throw new Error('Invalid DeepSeek message');
    const role = message.role;
    const content = message.content;
    if (!['system', 'user', 'assistant'].includes(role)) {
      throw new Error('Invalid DeepSeek message');
    }
    if (typeof content === 'string') {
      totalCharacters += content.length;
      return { role, content };
    }
    if (!Array.isArray(content) || content.length === 0) {
      throw new Error('Invalid DeepSeek message content');
    }
    const parts = content.flatMap((part) => {
      if (!isPlainObject(part)) {
        throw new Error('Invalid DeepSeek content block');
      }
      if (part.type === 'input_text' && typeof part.text === 'string') {
        totalCharacters += part.text.length;
        return [{ type: 'text', text: part.text }];
      }
      if (part.type === 'text' && typeof part.text === 'string') {
        totalCharacters += part.text.length;
        return [{ type: 'text', text: part.text }];
      }
      if (
        part.type === 'image_url' &&
        isPlainObject(part.image_url) &&
        typeof part.image_url.url === 'string'
      ) {
        if (imageCount >= limits.images) return [];
        imageCount += 1;
        return [
          {
            type: 'image_url',
            image_url: {
              url: deepSeekMediaUrl(part.image_url.url, 'image'),
            },
          },
        ];
      }
      if (
        part.type === 'video_url' &&
        isPlainObject(part.video_url) &&
        typeof part.video_url.url === 'string'
      ) {
        if (videoCount >= limits.videos) return [];
        videoCount += 1;
        return [
          {
            type: 'video_url',
            video_url: {
              url: deepSeekMediaUrl(part.video_url.url, 'video'),
            },
          },
        ];
      }
      throw new Error('Invalid DeepSeek content block');
    });
    return { role, content: parts };
  });
  if (totalCharacters > limits.promptCharacters) {
    throw new Error('AI 文本素材超过模型输入上限，请精简后重试');
  }

  const result = { model, messages, max_tokens: maxOutputTokens };
  if (payload.response_format?.type === 'json_object') {
    result.response_format = { type: 'json_object' };
  }
  if (payload.temperature != null) {
    result.temperature = Math.min(
      1.5,
      Math.max(0, Number(payload.temperature) || 0),
    );
  }
  return result;
}

function zhipuMediaUrl(value, kind) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new Error(`Invalid Zhipu ${kind} URL`);
  }
  if (value.startsWith('data:')) {
    if (kind !== 'image') throw new Error('Zhipu video must use an HTTPS URL');
    if (
      !/^data:image\/(?:png|jpeg|webp);base64,[A-Za-z0-9+/]+={0,2}$/.test(
        value,
      )
    ) {
      throw new Error('Invalid Zhipu image data URL');
    }
    return value;
  }
  let parsed;
  try {
    parsed = new URL(value);
  } catch {
    throw new Error(`Invalid Zhipu ${kind} URL`);
  }
  if (parsed.protocol !== 'https:' || parsed.username || parsed.password) {
    throw new Error(`Zhipu ${kind} URL must use HTTPS`);
  }
  return value;
}

function zhipuPayload(payload, model, maxOutputTokens, limits) {
  if (!Array.isArray(payload.messages) || payload.messages.length === 0) {
    throw new Error('Zhipu payload requires messages');
  }
  if (payload.messages.length > 30) {
    throw new Error('Too many Zhipu messages');
  }
  let totalCharacters = 0;
  let imageCount = 0;
  let videoCount = 0;
  const messages = payload.messages.map((message) => {
    if (!isPlainObject(message)) throw new Error('Invalid Zhipu message');
    if (!['system', 'user', 'assistant'].includes(message.role)) {
      throw new Error('Invalid Zhipu message role');
    }
    if (typeof message.content === 'string') {
      totalCharacters += message.content.length;
      return { role: message.role, content: message.content };
    }
    if (
      message.role === 'system' ||
      !Array.isArray(message.content) ||
      message.content.length === 0 ||
      message.content.length > maxContentParts
    ) {
      throw new Error('Invalid Zhipu message content');
    }
    const content = message.content.flatMap((part) => {
      if (!isPlainObject(part)) throw new Error('Invalid Zhipu content');
      if (part.type === 'text' && typeof part.text === 'string') {
        totalCharacters += part.text.length;
        return [{ type: 'text', text: part.text }];
      }
      if (
        part.type === 'image_url' &&
        isPlainObject(part.image_url) &&
        typeof part.image_url.url === 'string'
      ) {
        if (imageCount >= limits.images) return [];
        imageCount += 1;
        return [
          {
            type: 'image_url',
            image_url: {
              url: zhipuMediaUrl(part.image_url.url, 'image'),
            },
          },
        ];
      }
      if (
        part.type === 'video_url' &&
        isPlainObject(part.video_url) &&
        typeof part.video_url.url === 'string'
      ) {
        if (videoCount >= limits.videos) return [];
        videoCount += 1;
        return [
          {
            type: 'video_url',
            video_url: {
              url: zhipuMediaUrl(part.video_url.url, 'video'),
            },
          },
        ];
      }
      throw new Error('Invalid Zhipu content block');
    });
    return { role: message.role, content };
  });
  if (totalCharacters > limits.promptCharacters) {
    throw new Error('AI 文本素材超过模型输入上限，请精简后重试');
  }

  const result = { model, messages, max_tokens: maxOutputTokens };
  if (payload.response_format?.type === 'json_object') {
    result.response_format = { type: 'json_object' };
  }
  if (payload.temperature !== undefined) {
    const temperature = Number(payload.temperature);
    if (!Number.isFinite(temperature) || temperature < 0 || temperature > 1) {
      throw new Error('Invalid Zhipu temperature');
    }
    result.temperature = temperature;
  }
  if (payload.top_p !== undefined) {
    const topP = Number(payload.top_p);
    if (!Number.isFinite(topP) || topP < 0.01 || topP > 1) {
      throw new Error('Invalid Zhipu top_p');
    }
    result.top_p = topP;
  }
  if (isPlainObject(payload.thinking)) {
    if (payload.thinking.type !== 'enabled') {
      throw new Error('Invalid Zhipu thinking mode');
    }
    result.thinking = {
      type: 'enabled',
      ...(payload.thinking.clear_thinking === false
        ? { clear_thinking: false }
        : {}),
    };
  }
  if (typeof payload.reasoning_effort === 'string') {
    if (
      !['none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'].includes(
        payload.reasoning_effort,
      )
    ) {
      throw new Error('Invalid Zhipu reasoning effort');
    }
    result.reasoning_effort = payload.reasoning_effort;
  }
  return result;
}

async function chat({ request, env }) {
  if (!allowedOrigin(request, env)) {
    return jsonResponse({ error: '不允许的请求来源' }, 403);
  }

  if (!hasBearerAuthorization(request)) {
    return jsonResponse({ error: '店铺登录状态无效，请重新登录后再试' }, 401);
  }

  const contentLength = Number(request.headers.get('Content-Length') ?? 0);
  if (contentLength > maxRequestBytes) {
    return jsonResponse({ error: 'AI 请求内容过大' }, 413);
  }

  let body;
  try {
    const reader = request.body?.getReader();
    if (!reader) throw new Error('Empty request');
    const decoder = new TextDecoder();
    let bytes = 0;
    let text = '';
    while (true) {
      const chunk = await reader.read();
      if (chunk.done) break;
      bytes += chunk.value.byteLength;
      if (bytes > maxRequestBytes) {
        await reader.cancel();
        return jsonResponse({ error: 'AI 请求内容过大' }, 413);
      }
      text += decoder.decode(chunk.value, { stream: true });
    }
    text += decoder.decode();
    body = JSON.parse(text);
  } catch {
    return jsonResponse({ error: 'AI 请求格式无效' }, 400);
  }
  if (!isPlainObject(body) || !isPlainObject(body.payload)) {
    return jsonResponse({ error: 'AI 请求格式无效' }, 400);
  }

  const provider = body.provider;
  if (!['openai', 'qwen', 'deepseek', 'zhipu', 'gemini'].includes(provider)) {
    return jsonResponse({ error: '不支持的 AI 服务商' }, 400);
  }

  let model;
  try {
    model = resolveModel(env, provider, body.model);
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }

  const maxOutputTokens = clampInteger(
    body.maxOutputTokens,
    64,
    16000,
    1200,
  );
  const limits = inputLimits(provider);
  let upstreamPayload;
  let filteredImageCount = 0;
  try {
    upstreamPayload =
      provider === 'openai' || provider === 'qwen'
        ? openAiPayload(body.payload, model, maxOutputTokens, limits)
        : provider === 'gemini'
          ? geminiPayload(body.payload, maxOutputTokens, limits)
        : provider === 'zhipu'
          ? zhipuPayload(body.payload, model, maxOutputTokens, limits)
          : deepSeekPayload(body.payload, model, maxOutputTokens, limits);
    if (provider === 'openai' || provider === 'qwen') {
      const filtered = await removeUnsupportedResponseImages(
        upstreamPayload.input,
      );
      upstreamPayload.input = filtered.input;
      filteredImageCount = filtered.filteredImageCount;
    }
  } catch (error) {
    return jsonResponse({ error: error.message }, 400);
  }

  let configs;
  try {
    configs = upstreamConfigs(env, provider, model);
  } catch (error) {
    return jsonResponse({ error: error.message }, 503);
  }

  let fallbackFrom = null;
  let fallbackReason = null;
  let lastFailure = null;
  for (const config of configs) {
    let upstream;
    try {
      upstream = await fetch(config.url, {
        method: 'POST',
        headers: config.headers,
        body: JSON.stringify(upstreamPayload),
        signal: AbortSignal.timeout(110_000),
      });
    } catch {
      lastFailure = {
        error: 'AI 服务连接超时，请稍后重试',
        status: 504,
        upstream: config.route,
      };
      if (config.routing === 'cloudflare-gateway') {
        fallbackFrom = config.route;
        fallbackReason = lastFailure.error;
      }
      continue;
    }

    const text = await upstream.text();
    let result;
    let parsed = false;
    try {
      result = JSON.parse(text);
      parsed = true;
    } catch {
      result = { error: text.slice(0, 500) };
    }
    if (!upstream.ok || !parsed) {
      lastFailure = {
        error: parsed
          ? upstreamErrorMessage(result, 'AI 服务请求失败')
          : 'AI 服务返回了无法识别的数据',
        status:
          parsed && upstream.status >= 400 && upstream.status < 500
            ? 400
            : 502,
        upstream: config.route,
      };
      if (config.routing === 'cloudflare-gateway') {
        fallbackFrom = config.route;
        fallbackReason = lastFailure.error;
      }
      continue;
    }

    return jsonResponse({
      provider,
      model,
      upstream: config.route,
      ...(fallbackFrom
        ? { fallbackFrom, fallbackReason, fallbackUsed: true }
        : {}),
      requestId:
        upstream.headers.get('x-request-id') ??
        upstream.headers.get('x-goog-request-id'),
      filteredImageCount,
      result,
    });
  }

  return jsonResponse(
    {
      error: lastFailure?.error ?? 'AI 服务请求失败',
      upstream: lastFailure?.upstream,
      ...(fallbackFrom ? { fallbackFrom, fallbackReason } : {}),
    },
    lastFailure?.status ?? 502,
  );
}

export function onRequestPost(context) {
  return chat(context);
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
