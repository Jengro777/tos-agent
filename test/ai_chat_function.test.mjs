import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestPost } from '../functions/api/ai/chat.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function context(body, headers = {}) {
  return {
    request: new Request('https://agent.example.com/api/ai/chat', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer seller-session',
        'Content-Type': 'application/json',
        ...headers,
      },
      body: JSON.stringify(body),
    }),
    env: {
      OPENAI_API_KEY: 'test-key',
      DASHSCOPE_API_KEY: 'test-key',
      DEEPSEEK_API_KEY: 'test-key',
      ZHIPU_API_KEY: 'test-key',
      GEMINI_API_KEY: 'test-key',
    },
  };
}

function openAiRequest(input, maxOutputTokens = 12000) {
  return {
    provider: 'openai',
    model: 'gpt-5.1',
    maxOutputTokens,
    payload: { instructions: 'Generate from supplied materials.', input },
  };
}

const pngBytes = new Uint8Array([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
]);
const gifBytes = new Uint8Array([0x47, 0x49, 0x46, 0x38, 0x39, 0x61]);

function mockUpstream() {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    if (init.headers?.Accept === 'image/*') {
      return new Response(pngBytes, {
        headers: { 'Content-Type': 'image/png' },
      });
    }
    calls.push({ url, headers: init.headers, body: JSON.parse(init.body) });
    return Response.json({ output: [] }, { headers: { 'x-request-id': 'req-1' } });
  };
  return calls;
}

test('forwards text and supplied product images with a 12000 token budget', async () => {
  const calls = mockUpstream();
  const imageUrl = 'data:image/png;base64,iVBORw0KGgo=';
  const input = [{
    role: 'user',
    content: [
      { type: 'input_text', text: 'Christmas nail stickers, ¥0.95.' },
      { type: 'input_image', image_url: imageUrl, detail: 'high', extra: 'omit' },
      { type: 'input_image', image_url: 'https://cdn.example.com/product.jpg' },
    ],
    extra: 'omit',
  }];
  const response = await onRequestPost(context(openAiRequest(input)));

  assert.equal(response.status, 200);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'https://api.openai.com/v1/responses');
  assert.equal(calls[0].body.max_output_tokens, 12000);
  assert.equal(calls[0].body.model, 'gpt-5.1');
  assert.deepEqual(calls[0].body.input, [{
    role: 'user',
    content: [
      { type: 'input_text', text: 'Christmas nail stickers, ¥0.95.' },
      { type: 'input_image', image_url: imageUrl, detail: 'high' },
      { type: 'input_image', image_url: 'https://cdn.example.com/product.jpg' },
    ],
  }]);
  assert.equal((await response.json()).requestId, 'req-1');
});

test('retains string inputs and clamps output tokens for both providers', async () => {
  const calls = mockUpstream();
  for (const [requested, expected] of [[999999, 16000], [1, 64], ['bad', 1200]]) {
    const response = await onRequestPost(context(openAiRequest('Reply OK', requested)));
    assert.equal(response.status, 200);
    assert.equal(calls.at(-1).body.input, 'Reply OK');
    assert.equal(calls.at(-1).body.max_output_tokens, expected);
  }
  const deepSeek = await onRequestPost(context({
    provider: 'deepseek',
    model: 'deepseek-flash',
    maxOutputTokens: 12000,
    payload: { messages: [{ role: 'user', content: 'Generate a listing.' }] },
  }));
  assert.equal(deepSeek.status, 200);
  assert.equal(calls.at(-1).body.max_tokens, 12000);
});

test('accepts model identifiers returned by provider discovery APIs', async () => {
  const calls = mockUpstream();
  const response = await onRequestPost(context({
    provider: 'openai',
    model: 'gpt-provider-discovered-2027',
    maxOutputTokens: 64,
    payload: { instructions: 'test', input: 'OK' },
  }));

  assert.equal(response.status, 200);
  assert.equal(calls[0].body.model, 'gpt-provider-discovered-2027');
});

test('routes Bailian through the supported Responses endpoint', async () => {
  const calls = mockUpstream();
  const response = await onRequestPost(context({
    provider: 'qwen',
    model: 'qwen3.8-max',
    maxOutputTokens: 12000,
    payload: {
      input: [{
        role: 'user',
        content: [
          { type: 'input_text', text: 'Describe this product.' },
          {
            type: 'input_image',
            image_url: 'https://cdn.example.com/product.jpg',
          },
        ],
      }],
      previous_response_id: 'resp_previous',
      store: true,
      reasoning: { effort: 'medium', ignored: true },
      temperature: 0.4,
      text: {
        format: {
          type: 'json_schema',
          name: 'product',
          strict: true,
          schema: { type: 'object' },
        },
      },
    },
  }));

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/compatible-mode/v1/responses',
  );
  assert.equal(calls[0].body.model, 'qwen3.8-max');
  assert.equal(calls[0].body.previous_response_id, 'resp_previous');
  assert.equal(calls[0].body.store, true);
  assert.deepEqual(calls[0].body.reasoning, { effort: 'medium' });
  assert.equal(calls[0].body.temperature, 0.4);
  assert.equal(calls[0].body.instructions, undefined);
  assert.equal(calls[0].body.text.format.type, 'json_schema');
});

test('filters unreadable images before sending a Qwen request', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    if (init.headers?.Accept === 'image/*') {
      return new Response(
        url.includes('broken') ? gifBytes : pngBytes,
        { headers: { 'Content-Type': 'image/gif' } },
      );
    }
    calls.push({ url, body: JSON.parse(init.body) });
    return Response.json({ output: [] });
  };
  const response = await onRequestPost(context({
    provider: 'qwen',
    model: 'qwen4-max',
    maxOutputTokens: 12000,
    payload: {
      input: [{
        role: 'user',
        content: [
          { type: 'input_text', text: 'Inspect the supplied product images.' },
          {
            type: 'input_image',
            image_url: 'https://cdn.example.com/broken.jpg',
          },
          {
            type: 'input_image',
            image_url: 'https://cdn.example.com/valid.jpg',
          },
          {
            type: 'input_image',
            image_url: 'data:image/gif;base64,R0lGODlh',
          },
        ],
      }],
    },
  }));

  assert.equal(response.status, 200);
  assert.equal(calls.length, 1);
  const content = calls[0].body.input[0].content;
  assert.equal(content.length, 2);
  assert.equal(content[1].image_url, 'https://cdn.example.com/valid.jpg');
  assert.equal((await response.json()).filteredImageCount, 2);
});

test('rejects malformed image payloads without calling the provider', async () => {
  const calls = mockUpstream();
  const invalidParts = [
    { type: 'input_image', image_url: 'blob:https://example.com/local-file' },
    { type: 'input_image', image_url: 'https://user:secret@example.com/image' },
    { type: 'input_image', image_url: 'data:text/html;base64,YWJj' },
    { type: 'input_image', image_url: 'data:image/png;base64,not base64' },
    { type: 'input_image', image_url: 'data:image/png;base64,YQ' },
    { type: 'input_image', image_url: 'https://example.com/image', detail: 'invalid' },
    { type: 'input_file', file_id: 'file-1' },
  ];
  for (const part of invalidParts) {
    const response = await onRequestPost(context(openAiRequest([
      { role: 'user', content: [part] },
    ])));
    assert.equal(response.status, 400);
  }
  assert.equal(calls.length, 0);
});

test('applies text and message-count limits to multimodal input', async () => {
  const calls = mockUpstream();
  const cases = [
    [{
      role: 'user',
      content: [{ type: 'input_text', text: 'a'.repeat(1_000_001) }],
    }],
    Array.from({ length: 31 }, () => ({
      role: 'user', content: [{ type: 'input_text', text: 'image' }],
    })),
  ];
  for (const input of cases) {
    const response = await onRequestPost(context(openAiRequest(input)));
    assert.equal(response.status, 400);
  }
  assert.equal(calls.length, 0);
});

test('accepts long visual prompts and keeps DeepSeek at its own text budget', async () => {
  const calls = mockUpstream();
  const openAi = await onRequestPost(
    context(openAiRequest('a'.repeat(300_000))),
  );
  assert.equal(openAi.status, 200);

  const deepSeek = await onRequestPost(context({
    provider: 'deepseek',
    model: 'deepseek-flash',
    payload: {
      messages: [{ role: 'user', content: 'a'.repeat(200_001) }],
    },
  }));
  assert.equal(deepSeek.status, 400);
  assert.equal(calls.length, 1);
});

test('uses model-specific image limits and trims excess media defensively', async () => {
  const calls = mockUpstream();
  const requestWithImages = (provider, count) => {
    if (provider === 'zhipu') {
      return {
        provider,
        model: 'glm-5.3-flash',
        payload: {
          messages: [{
            role: 'user',
            content: Array.from({ length: count }, (_, index) => ({
              type: 'image_url',
              image_url: { url: `https://example.com/${index}.jpg` },
            })),
          }],
        },
      };
    }
    return openAiRequest([{
      role: 'user',
      content: Array.from({ length: count }, (_, index) => ({
        type: 'input_image',
        image_url: `https://example.com/${index}.jpg`,
      })),
    }]);
  };

  const openAi = await onRequestPost(context(requestWithImages('openai', 25)));
  assert.equal(openAi.status, 200);
  assert.equal(
    calls.at(-1).body.input[0].content.filter(
      (part) => part.type === 'input_image',
    ).length,
    25,
  );

  const zhipu = await onRequestPost(context(requestWithImages('zhipu', 25)));
  assert.equal(zhipu.status, 200);
  assert.equal(
    calls.at(-1).body.messages[0].content.filter(
      (part) => part.type === 'image_url',
    ).length,
    20,
  );
});

test('accepts image bytes above the former text-only request limit', async () => {
  const calls = mockUpstream();
  const imageUrl = `data:image/jpeg;base64,/9j/${'YWFh'.repeat(200000)}`;
  const response = await onRequestPost(context(openAiRequest([{
    role: 'user', content: [{ type: 'input_image', image_url: imageUrl }],
  }])));
  assert.equal(response.status, 200);
  assert.equal(calls[0].body.input[0].content[0].image_url, imageUrl);
});

test('bounds actual request bytes even without Content-Length', async () => {
  const calls = mockUpstream();
  const requestContext = context(openAiRequest('a'.repeat(12 * 1024 * 1024)));
  assert.equal(requestContext.request.headers.get('Content-Length'), null);
  const response = await onRequestPost(requestContext);
  assert.equal(response.status, 413);
  assert.equal(calls.length, 0);
});

test('routes DeepSeek image and video understanding blocks', async () => {
  const calls = mockUpstream();
  const response = await onRequestPost(context({
    provider: 'deepseek',
    model: 'deepseek-flash',
    payload: {
      messages: [{
        role: 'user',
        content: [
          { type: 'text', text: 'Describe the attached product media.' },
          {
            type: 'image_url',
            image_url: { url: 'https://cdn.example.com/product.jpg' },
          },
          {
            type: 'video_url',
            video_url: { url: 'https://cdn.example.com/product.mp4' },
          },
        ],
      }],
    },
  }));
  assert.equal(response.status, 200);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'https://api.deepseek.com/chat/completions');
  assert.deepEqual(calls[0].body.messages[0].content, [
    { type: 'text', text: 'Describe the attached product media.' },
    {
      type: 'image_url',
      image_url: { url: 'https://cdn.example.com/product.jpg' },
    },
    {
      type: 'video_url',
      video_url: { url: 'https://cdn.example.com/product.mp4' },
    },
  ]);
});

test('routes Zhipu chat with image and video understanding blocks', async () => {
  const calls = mockUpstream();
  const response = await onRequestPost(context({
    provider: 'zhipu',
    model: 'glm-5.3-flash',
    maxOutputTokens: 12000,
    payload: {
      messages: [
        { role: 'system', content: 'Analyze the product.' },
        {
          role: 'user',
          content: [
            { type: 'text', text: 'Describe the attached media.' },
            {
              type: 'image_url',
              image_url: { url: 'https://cdn.example.com/product.jpg' },
            },
            {
              type: 'video_url',
              video_url: { url: 'https://cdn.example.com/product.mp4' },
            },
          ],
        },
      ],
      response_format: { type: 'json_object' },
      temperature: 0.6,
      top_p: 0.95,
      thinking: { type: 'enabled', clear_thinking: false },
      reasoning_effort: 'high',
    },
  }));

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://open.bigmodel.cn/api/paas/v4/chat/completions',
  );
  assert.equal(calls[0].headers.Authorization, 'Bearer test-key');
  assert.equal(calls[0].body.model, 'glm-5.3-flash');
  assert.equal(calls[0].body.max_tokens, 12000);
  assert.deepEqual(calls[0].body.response_format, { type: 'json_object' });
  assert.deepEqual(calls[0].body.thinking, {
    type: 'enabled',
    clear_thinking: false,
  });
  assert.equal(calls[0].body.reasoning_effort, 'high');
  assert.deepEqual(calls[0].body.messages[1].content, [
    { type: 'text', text: 'Describe the attached media.' },
    {
      type: 'image_url',
      image_url: { url: 'https://cdn.example.com/product.jpg' },
    },
    {
      type: 'video_url',
      video_url: { url: 'https://cdn.example.com/product.mp4' },
    },
  ]);
});

test('rejects invalid or insecure Zhipu media URLs before calling upstream', async () => {
  const calls = mockUpstream();
  for (const block of [
    { type: 'image_url', image_url: { url: 'http://example.com/a.png' } },
    { type: 'video_url', video_url: { url: 'data:video/mp4;base64,YQ==' } },
  ]) {
    const response = await onRequestPost(context({
      provider: 'zhipu',
      model: 'glm-5.3-flash',
      payload: {
        messages: [{ role: 'user', content: [block] }],
      },
    }));
    assert.equal(response.status, 400);
  }
  assert.equal(calls.length, 0);
});

test('routes Gemini content with native multimodal and structured fields', async () => {
  const calls = mockUpstream();
  const response = await onRequestPost(context({
    provider: 'gemini',
    model: 'models/gemini-3.8-flash',
    maxOutputTokens: 12000,
    payload: {
      system_instruction: {
        parts: [{ text: 'Return a product listing.' }],
      },
      contents: [{
        role: 'user',
        parts: [
          { text: 'Describe this product.' },
          {
            inline_data: {
              mime_type: 'image/png',
              data: 'aW1hZ2U=',
            },
          },
          {
            file_data: {
              mime_type: 'image/jpeg',
              file_uri: 'https://cdn.example.com/product.jpg',
            },
          },
        ],
      }],
      generation_config: {
        response_mime_type: 'application/json',
        response_json_schema: {
          type: 'object',
          additionalProperties: false,
          properties: { title: { type: 'string' } },
        },
        temperature: 0.4,
      },
    },
  }));

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://generativelanguage.googleapis.com/v1beta/models/' +
      'gemini-3.8-flash:generateContent',
  );
  assert.equal(calls[0].headers['x-goog-api-key'], 'test-key');
  assert.equal(calls[0].body.model, undefined);
  assert.deepEqual(calls[0].body.systemInstruction, {
    parts: [{ text: 'Return a product listing.' }],
  });
  assert.deepEqual(calls[0].body.contents[0].parts[1], {
    inline_data: { mime_type: 'image/png', data: 'aW1hZ2U=' },
  });
  assert.equal(calls[0].body.generationConfig.maxOutputTokens, 12000);
  assert.equal(
    calls[0].body.generationConfig.responseMimeType,
    'application/json',
  );
  assert.equal(
    calls[0].body.generationConfig.responseJsonSchema.type,
    'object',
  );
  assert.equal(calls[0].body.generationConfig.temperature, 0.4);
});

test('rejects malformed Gemini media before calling upstream', async () => {
  const calls = mockUpstream();
  for (const part of [
    {
      inline_data: {
        mime_type: 'image/gif',
        data: 'R0lGODlhAQABAIAAAAAAAP///yw=',
      },
    },
    {
      inline_data: {
        mime_type: 'image/png',
        data: 'not base64',
      },
    },
    {
      file_data: {
        mime_type: 'image/png',
        file_uri: 'http://example.com/product.png',
      },
    },
  ]) {
    const response = await onRequestPost(context({
      provider: 'gemini',
      model: 'gemini-3.8-flash',
      payload: {
        contents: [{ role: 'user', parts: [part] }],
      },
    }));
    assert.equal(response.status, 400);
  }
  assert.equal(calls.length, 0);
});

test('prefers Cloudflare AI Gateway and falls back to the direct provider', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), headers: init.headers });
    if (String(url).includes('gateway.ai.cloudflare.com')) {
      return Response.json(
        { error: { message: 'Gateway unavailable' } },
        { status: 503 },
      );
    }
    return Response.json(
      { output: [] },
      { headers: { 'x-request-id': 'direct-request' } },
    );
  };

  const requestContext = context(openAiRequest('Use the fallback route.'));
  Object.assign(requestContext.env, {
    AI_GATEWAY_BYOK_PROVIDERS: 'openai',
    CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID: 'account-id',
    CLOUDFLARE_AI_GATEWAY_ID: 'product-gateway',
    CLOUDFLARE_AI_GATEWAY_TOKEN: 'gateway-token',
    CLOUDFLARE_AI_GATEWAY_BYOK_ALIAS: 'production',
  });
  const response = await onRequestPost(requestContext);
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 2);
  assert.equal(
    calls[0].url,
    'https://gateway.ai.cloudflare.com/v1/account-id/product-gateway/' +
      'openai/responses',
  );
  assert.equal(
    calls[0].headers['cf-aig-authorization'],
    'Bearer gateway-token',
  );
  assert.equal(calls[0].headers['cf-aig-byok-alias'], 'production');
  assert.equal(calls[0].headers.Authorization, undefined);
  assert.equal(calls[1].url, 'https://api.openai.com/v1/responses');
  assert.equal(calls[1].headers.Authorization, 'Bearer test-key');
  assert.equal(body.upstream, 'OpenAI 直连');
  assert.equal(
    body.fallbackFrom,
    'Cloudflare AI Gateway · OpenAI BYOK',
  );
  assert.equal(body.fallbackReason, 'Gateway unavailable');
  assert.equal(body.fallbackUsed, true);
  assert.equal(body.requestId, 'direct-request');
});

test('can disable direct fallback for a Gateway-only route', async () => {
  const calls = [];
  globalThis.fetch = async (url) => {
    calls.push(String(url));
    return Response.json(
      { error: { message: 'Gateway unavailable' } },
      { status: 503 },
    );
  };

  const requestContext = context(openAiRequest('Gateway only.'));
  Object.assign(requestContext.env, {
    AI_GATEWAY_BYOK_PROVIDERS: 'openai',
    AI_GATEWAY_BYOK_FALLBACK_TO_DIRECT: 'false',
    CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID: 'account-id',
    CLOUDFLARE_AI_GATEWAY_TOKEN: 'gateway-token',
  });
  const response = await onRequestPost(requestContext);

  assert.equal(response.status, 502);
  assert.equal(calls.length, 1);
  assert.ok(calls[0].includes('gateway.ai.cloudflare.com'));
});
