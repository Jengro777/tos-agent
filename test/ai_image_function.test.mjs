import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestPost } from '../functions/api/ai/image.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function context(body, env = {}) {
  return {
    request: new Request('https://agent.example.com/api/ai/image', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer seller-session',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(body),
    }),
    env: {
      OPENAI_API_KEY: 'test-key',
      OPENAI_IMAGE_MODEL: 'gpt-image-2',
      AI_IMAGE_PROVIDER: 'openai',
      ...env,
    },
  };
}

test('generates a square image and returns base64 for merchant upload', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, body: JSON.parse(init.body) });
    return Response.json(
      { data: [{ b64_json: 'aW1hZ2U=', revised_prompt: 'clean variant' }] },
      { headers: { 'x-request-id': 'image-1' } },
    );
  };

  const response = await onRequestPost(
    context({ prompt: 'Generate a black shirt thumbnail.' }),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'https://api.openai.com/v1/images/generations');
  assert.equal(calls[0].body.model, 'gpt-image-2');
  assert.equal(calls[0].body.size, '1024x1024');
  assert.equal(calls[0].body.quality, 'medium');
  assert.equal(body.image.base64, 'aW1hZ2U=');
  assert.equal(body.image.mimeType, 'image/png');
  assert.equal(body.requestId, 'image-1');
});

test('uses image editing with a product reference when supplied', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, init });
    if (String(url).startsWith('https://cdn.example.com/')) {
      return new Response(new Uint8Array([1, 2, 3]), {
        headers: { 'Content-Type': 'image/jpeg' },
      });
    }
    return Response.json({ data: [{ b64_json: 'ZWRpdGVk' }] });
  };

  const response = await onRequestPost(
    context({
      prompt: 'Change the shirt color to white.',
      referenceImageUrl: 'https://cdn.example.com/product.jpg',
    }),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 2);
  assert.equal(calls[1].url, 'https://api.openai.com/v1/images/edits');
  assert.ok(calls[1].init.body instanceof FormData);
  assert.equal(calls[1].init.body.get('model'), 'gpt-image-2');
  assert.equal(calls[1].init.body.get('prompt'), 'Change the shirt color to white.');
  assert.equal(calls[1].init.body.get('size'), '1024x1024');
  assert.equal(body.image.base64, 'ZWRpdGVk');
});

test('rejects insecure reference URLs without calling OpenAI', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return Response.json({});
  };

  const response = await onRequestPost(
    context({
      prompt: 'Generate a variant.',
      referenceImageUrl: 'http://localhost/private.png',
    }),
  );

  assert.equal(response.status, 400);
  assert.equal(calls, 0);
});

test('generates with Bailian OpenAI-compatible images and returns base64', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, body: JSON.parse(init.body) });
    return Response.json({
      created: 1,
      data: [{ b64_json: 'cXdlbg==' }],
      usage: { output_image_count: 1 },
    });
  };

  const response = await onRequestPost(
    context(
      {
        provider: 'qwen',
        prompt: 'Generate a clean product thumbnail.',
      },
      {
        DASHSCOPE_API_KEY: 'bailian-key',
        QWEN_IMAGE_MODEL: 'qwen-image-3.0-pro',
      },
    ),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/compatible-mode/v1/images/generations',
  );
  assert.equal(calls[0].body.model, 'qwen-image-3.0-pro');
  assert.equal(calls[0].body.size, '1024x1024');
  assert.equal(calls[0].body.response_format, 'b64_json');
  assert.equal(body.image.base64, 'cXdlbg==');
  assert.equal(body.provider, 'qwen');
});

test('uses Bailian native multimodal editing for a product reference', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, body: JSON.parse(init.body) });
    return Response.json({
      output: {
        choices: [{
          message: {
            content: [{
              image: 'data:image/png;base64,ZWRpdGVk',
            }],
          },
        }],
      },
      request_id: 'bailian-request',
    });
  };

  const response = await onRequestPost(
    context(
      {
        provider: 'qwen',
        prompt: 'Change the background to white.',
        referenceImageUrl: 'https://cdn.example.com/product.jpg',
      },
      { DASHSCOPE_API_KEY: 'bailian-key' },
    ),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation',
  );
  assert.deepEqual(calls[0].body.input.messages[0].content, [
    { image: 'https://cdn.example.com/product.jpg' },
    { text: 'Change the background to white.' },
  ]);
  assert.equal(calls[0].body.parameters.response_format, 'b64_json');
  assert.equal(calls[0].body.parameters.size, '1024*1024');
  assert.equal(body.image.base64, 'ZWRpdGVk');
  assert.equal(body.image.mimeType, 'image/png');
});

test('does not send b64_json to Bailian models that only support URLs', async () => {
  let requestBody;
  globalThis.fetch = async (_url, init) => {
    requestBody = JSON.parse(init.body);
    return Response.json({ data: [{ b64_json: 'dXJs' }] });
  };

  const response = await onRequestPost(
    context(
      {
        provider: 'qwen',
        model: 'qwen-image-2.1-pro',
        prompt: 'Generate a product image.',
      },
      { DASHSCOPE_API_KEY: 'bailian-key' },
    ),
  );

  assert.equal(response.status, 200);
  assert.equal(requestBody.model, 'qwen-image-2.1-pro');
  assert.equal(requestBody.response_format, undefined);
});

test('generates with Zhipu GLM-Image and downloads its temporary URL', async () => {
  const calls = [];
  globalThis.fetch = async (url, init = {}) => {
    calls.push({ url: String(url), init });
    if (String(url).startsWith('https://cdn.bigmodel.cn/')) {
      return new Response(new Uint8Array([137, 80, 78, 71]), {
        headers: { 'Content-Type': 'image/png' },
      });
    }
    return Response.json({
      created: 1,
      data: [{ url: 'https://cdn.bigmodel.cn/generated/product.png' }],
    });
  };

  const response = await onRequestPost(
    context(
      {
        provider: 'zhipu',
        prompt: 'A clean ecommerce product thumbnail.',
      },
      {
        ZHIPU_API_KEY: 'zhipu-key',
        ZHIPU_IMAGE_MODEL: 'glm-image',
      },
    ),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 2);
  assert.equal(
    calls[0].url,
    'https://open.bigmodel.cn/api/paas/v4/images/generations',
  );
  assert.equal(calls[0].init.headers.Authorization, 'Bearer zhipu-key');
  assert.deepEqual(JSON.parse(calls[0].init.body), {
    model: 'glm-image',
    prompt: 'A clean ecommerce product thumbnail.',
    size: '1280x1280',
    quality: 'hd',
    watermark_enabled: false,
  });
  assert.equal(body.provider, 'zhipu');
  assert.equal(body.image.mimeType, 'image/png');
  assert.equal(body.image.base64, 'iVBORw==');
});

test('does not silently discard a reference image for Zhipu text-to-image', async () => {
  let called = false;
  globalThis.fetch = async () => {
    called = true;
    return Response.json({});
  };
  const response = await onRequestPost(
    context(
      {
        provider: 'zhipu',
        prompt: 'Make a product image.',
        referenceImageUrl: 'https://cdn.example.com/product.jpg',
      },
      { ZHIPU_API_KEY: 'zhipu-key' },
    ),
  );
  assert.equal(response.status, 400);
  assert.equal(called, false);
});

test('generates a Gemini image edit from the product reference', async () => {
  const calls = [];
  globalThis.fetch = async (url, init = {}) => {
    calls.push({ url: String(url), init });
    if (String(url) === 'https://cdn.example.com/product.jpg') {
      return new Response(new Uint8Array([1, 2, 3]), {
        headers: { 'Content-Type': 'image/jpeg' },
      });
    }
    return Response.json({
      candidates: [{
        content: {
          parts: [{
            inlineData: {
              mimeType: 'image/png',
              data: 'Z2VtaW5pLWltYWdl',
            },
          }],
        },
      }],
    });
  };

  const response = await onRequestPost(
    context(
      {
        provider: 'gemini',
        prompt: 'Change the product background to white.',
        referenceImageUrl: 'https://cdn.example.com/product.jpg',
      },
      {
        GEMINI_API_KEY: 'gemini-key',
        GEMINI_IMAGE_MODEL: 'gemini-3.1-flash-image',
      },
    ),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 2);
  assert.equal(
    calls[1].url,
    'https://generativelanguage.googleapis.com/v1beta/models/' +
      'gemini-3.1-flash-image:generateContent',
  );
  assert.equal(calls[1].init.headers['x-goog-api-key'], 'gemini-key');
  const requestBody = JSON.parse(calls[1].init.body);
  assert.deepEqual(requestBody.contents[0].parts[0], {
    text: 'Change the product background to white.',
  });
  assert.deepEqual(requestBody.contents[0].parts[1], {
    inline_data: {
      mime_type: 'image/jpeg',
      data: 'AQID',
    },
  });
  assert.deepEqual(requestBody.generationConfig.responseModalities, [
    'TEXT',
    'IMAGE',
  ]);
  assert.equal(body.provider, 'gemini');
  assert.equal(body.image.base64, 'Z2VtaW5pLWltYWdl');
  assert.equal(body.image.mimeType, 'image/png');
});

test('falls back to direct OpenAI image generation when Gateway fails', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), headers: init.headers });
    if (String(url).includes('gateway.ai.cloudflare.com')) {
      return Response.json(
        { error: { message: 'Gateway unavailable' } },
        { status: 503 },
      );
    }
    return Response.json({ data: [{ b64_json: 'ZmFsbGJhY2s=' }] });
  };

  const response = await onRequestPost(
    context(
      { prompt: 'A clean product thumbnail.' },
      {
        AI_GATEWAY_BYOK_PROVIDERS: 'openai',
        CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID: 'account-id',
        CLOUDFLARE_AI_GATEWAY_TOKEN: 'gateway-token',
      },
    ),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 2);
  assert.equal(
    calls[0].url,
    'https://gateway.ai.cloudflare.com/v1/account-id/default/' +
      'openai/images/generations',
  );
  assert.equal(calls[0].headers['cf-aig-authorization'], 'Bearer gateway-token');
  assert.equal(calls[0].headers.Authorization, undefined);
  assert.equal(
    calls[1].url,
    'https://api.openai.com/v1/images/generations',
  );
  assert.equal(calls[1].headers.Authorization, 'Bearer test-key');
  assert.equal(body.upstream, 'OpenAI 直连');
  assert.equal(
    body.fallbackFrom,
    'Cloudflare AI Gateway · OpenAI BYOK',
  );
  assert.equal(body.fallbackUsed, true);
  assert.equal(body.image.base64, 'ZmFsbGJhY2s=');
});
