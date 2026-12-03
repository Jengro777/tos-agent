import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import {
  onRequestGet,
  onRequestPost,
} from '../functions/api/ai/models.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function context(env, headers = {}) {
  return {
    request: new Request('https://agent.example.com/api/ai/models', {
      headers: {
        Authorization: 'Bearer seller-session',
        ...headers,
      },
    }),
    env,
  };
}

function postContext(body) {
  return {
    request: new Request('https://agent.example.com/api/ai/models', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer seller-session',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(body),
    }),
    env: {},
  };
}

function bailianModelResponse() {
  return Response.json({
    code: null,
    message: null,
    success: true,
    output: {
      total: 1,
      page_no: 1,
      page_size: 100,
      models: [
        {
          model: 'qwen3.8-max',
          name: 'Qwen3.8-Max',
          provider: 'qwen',
          capabilities: ['Reasoning', 'VU', 'TG'],
          inference_metadata: {
            request_modality: ['Image', 'Text', 'Video'],
            response_modality: ['Text'],
          },
          model_info: {
            context_window: 1000000,
            max_output_tokens: 131072,
          },
        },
        {
          model: 'qwen-image-3.0-pro',
          name: 'Qwen Image 3.0 Pro',
          provider: 'qwen',
          capabilities: ['IG'],
          inference_metadata: {
            request_modality: ['Text'],
            response_modality: ['Image'],
          },
        },
      ],
    },
    request_id: 'model-request',
  });
}

test('loads actual text-generation models from each provider', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    called.push(url);
    if (url.includes('openai.com')) {
      return Response.json({
        object: 'list',
        data: [
          { id: 'gpt-5.1', object: 'model', created: 200, owned_by: 'openai' },
          {
            id: 'gpt-5.5-2026-04-23',
            object: 'model',
            created: 900,
            owned_by: 'openai',
          },
          {
            id: 'gpt-5.4-mini',
            object: 'model',
            created: 800,
            owned_by: 'openai',
          },
          {
            id: 'gpt-5-pro',
            object: 'model',
            created: 700,
            owned_by: 'openai',
          },
          {
            id: 'gpt-4.1',
            object: 'model',
            created: 650,
            owned_by: 'openai',
          },
          {
            id: 'gpt-4o-2024-08-06',
            object: 'model',
            created: 640,
            owned_by: 'openai',
          },
          {
            id: 'o3',
            object: 'model',
            created: 630,
            owned_by: 'openai',
          },
          {
            id: 'gpt-5.6-preview',
            object: 'model',
            created: 620,
            owned_by: 'openai',
          },
          {
            id: 'gpt-5-mini',
            object: 'model',
            created: 610,
            owned_by: 'openai',
          },
          {
            id: 'gpt-5-search-api',
            object: 'model',
            created: 600,
            owned_by: 'openai',
          },
          {
            id: 'gpt-image-1',
            object: 'model',
            created: 500,
            owned_by: 'openai',
          },
          {
            id: 'whisper-1',
            object: 'model',
            created: 400,
            owned_by: 'openai',
          },
          {
            id: 'text-embedding-3-large',
            object: 'model',
            created: 100,
            owned_by: 'openai',
          },
        ],
      });
    }
    return Response.json({
      object: 'list',
      data: [{
        id: 'deepseek-flash',
        object: 'model',
        name: 'DeepSeek Flash',
        owned_by: 'deepseek',
        input_modalities: ['text', 'image'],
        output_modalities: ['text'],
        context_window: 1048576,
      }],
    });
  };

  const response = await onRequestGet(context({
    OPENAI_API_KEY: 'openai-key',
    DEEPSEEK_API_KEY: 'deepseek-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(called.length, 2);
  assert.deepEqual(
    body.providers.openai.models.map((model) => model.id),
    [
      'gpt-5.1',
      'gpt-5.5-2026-04-23',
      'gpt-5.4-mini',
      'gpt-5-pro',
      'gpt-5-mini',
    ],
  );
  assert.deepEqual(body.providers.openai.recommendedModels, [
    'gpt-5.5-2026-04-23',
    'gpt-5.4-mini',
    'gpt-5.1',
    'gpt-5-pro',
    'gpt-5-mini',
  ]);
  assert.deepEqual(
    body.providers.openai.models[0].inputModalities,
    ['text', 'image', 'video'],
  );
  assert.equal(
    body.providers.openai.models.some((model) =>
      ['gpt-4.1', 'gpt-4o-2024-08-06', 'o3', 'gpt-5.6-preview'].includes(
        model.id,
      ),
    ),
    false,
  );
  assert.equal(body.providers.deepseek.models[0].id, 'deepseek-flash');
  assert.equal(body.providers.deepseek.models[0].displayName, 'DeepSeek Flash');
  assert.deepEqual(
    body.providers.deepseek.models[0].inputModalities,
    ['text', 'image'],
  );
  assert.equal(JSON.stringify(body).includes('openai-key'), false);
});

test('uses direct provider endpoints for model discovery', async () => {
  const called = [];
  globalThis.fetch = async (url) => {
    called.push(String(url));
    return Response.json({
      data: [{ id: 'direct-model', object: 'model', owned_by: 'provider' }],
    });
  };

  const response = await onRequestGet(context({
    OPENAI_API_KEY: 'direct-key',
    DEEPSEEK_API_KEY: 'direct-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.providers.openai.source, 'OpenAI');
  assert.equal(body.providers.deepseek.source, 'DeepSeek');
  assert.deepEqual(called.sort(), [
    'https://api.deepseek.com/models',
    'https://api.openai.com/v1/models',
  ]);
});

test('reports Qwen unavailable when list and permission requests both fail', async () => {
  const called = [];
  globalThis.fetch = async (url) => {
    called.push(String(url));
    return new Response('not supported', { status: 404 });
  };

  const response = await onRequestGet(context({
    DASHSCOPE_API_KEY: 'bailian-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  const url = new URL(called[0]);
  assert.equal(url.pathname, '/api/v1/models/permissions');
  assert.equal(url.searchParams.get('authorization_scope'), 'AUTHORIZED');
  assert.equal(url.searchParams.get('action'), 'INFERENCE');
  assert.equal(url.searchParams.get('page_no'), '1');
  assert.equal(url.searchParams.get('page_size'), '200');
  assert.equal(body.providers.qwen.available, false);
  assert.deepEqual(body.providers.qwen.models, []);
});

test('intersects official models with authorized inference permissions', async () => {
  const called = [];
  globalThis.fetch = async (url) => {
    called.push(String(url));
    if (String(url).includes('/api/v1/models/permissions')) {
      return Response.json({
        code: null,
        message: null,
        success: true,
        output: {
          total: 4,
          page_no: 1,
          page_size: 200,
          permissions: [
            {
              model: 'qwen3.8-max',
              name: 'Qwen3.8-Max',
              permissions: { inference: true },
            },
            {
              model: 'qwen-image-3.0-pro',
              name: 'Qwen Image',
              permissions: { inference: true },
            },
            {
              model: 'qwen3.5-flash',
              name: 'Qwen3.5-Flash',
              permissions: { inference: false },
            },
            {
              model: 'qwen2.5-max',
              name: 'Qwen2.5-Max',
              permissions: { inference: true },
            },
          ],
        },
        request_id: 'permission-request',
      });
    }
    return Response.json({
      code: null,
      message: null,
      success: true,
      output: {
        total: 3,
        page_no: 1,
        page_size: 20,
        models: [
          {
            model: 'qwen3.8-max',
            name: 'Qwen3.8-Max',
            provider: 'qwen',
            capabilities: ['Reasoning', 'VU', 'TG'],
            features: ['cache', 'function-calling'],
            published_time: '2026-08-02 12:14:32',
            inference_metadata: {
              request_modality: ['Image', 'Text', 'Video'],
              response_modality: ['Text'],
            },
            model_info: {
              context_window: 1000000,
              max_output_tokens: 131072,
            },
          },
          {
            model: 'qwen3.5-flash',
            name: 'Qwen3.5-Flash',
            provider: 'qwen',
            capabilities: ['TG'],
            inference_metadata: {
              request_modality: ['Text'],
              response_modality: ['Text'],
            },
          },
          {
            model: 'qwen2.5-max',
            name: 'Qwen2.5-Max',
            provider: 'qwen',
            capabilities: ['TG'],
            inference_metadata: {
              request_modality: ['Text'],
              response_modality: ['Text'],
            },
          },
        ],
      },
      request_id: 'request-1',
    });
  };

  const response = await onRequestGet(context({
    DASHSCOPE_API_KEY: 'bailian-key',
    BAILIAN_BASE_URL: 'https://workspace.cn-beijing.maas.aliyuncs.com',
  }));
  const body = await response.json();
  const model = body.providers.qwen.models[0];

  assert.equal(response.status, 200);
  assert.equal(called.length, 2);
  assert.equal(
    new URL(called[0]).origin,
    'https://workspace.cn-beijing.maas.aliyuncs.com',
  );
  assert.equal(new URL(called[1]).pathname, '/api/v1/models');
  assert.equal(new URL(called[1]).searchParams.get('capabilities'), 'TG');
  assert.equal(body.providers.qwen.models.length, 1);
  assert.equal(model.id, 'qwen3.8-max');
  assert.equal(model.displayName, 'Qwen3.8-Max');
  assert.equal(model.ownedBy, 'qwen');
  assert.deepEqual(model.inputModalities, ['image', 'text', 'video']);
  assert.deepEqual(model.outputModalities, ['text']);
  assert.equal(model.contextWindow, 1000000);
  assert.equal(model.maxOutputTokens, 131072);
  assert.equal(
    model.createdAt,
    Math.trunc(Date.parse('2026-08-02 12:14:32') / 1000),
  );
  assert.equal(JSON.stringify(body).includes('bailian-key'), false);
});

test('reports missing model credentials and requires a seller session', async () => {
  const missing = await onRequestGet(context({}));
  const missingBody = await missing.json();
  assert.equal(missing.status, 200);
  assert.equal(missingBody.providers.openai.available, false);
  assert.equal(missingBody.providers.qwen.available, false);
  assert.equal(missingBody.providers.deepseek.available, false);
  assert.equal(missingBody.providers.zhipu.available, false);
    assert.equal(missingBody.providers.gemini.available, false);

  const unauthorized = await onRequestGet(
    context({}, { Authorization: '' }),
  );
  assert.equal(unauthorized.status, 401);
});

test('returns the documented Zhipu chat catalog without exposing its key', async () => {
  let called = false;
  globalThis.fetch = async () => {
    called = true;
    throw new Error('Zhipu has no public model list endpoint');
  };
  const response = await onRequestGet(context({
    ZHIPU_API_KEY: 'zhipu-secret',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(called, false);
  assert.equal(body.providers.zhipu.available, true);
  assert.equal(body.providers.zhipu.source, '智谱 BigModel 官方模型目录');
  assert.equal(body.providers.zhipu.models[0].id, 'glm-5.3-flash');
  assert.deepEqual(
    body.providers.zhipu.models[0].inputModalities,
    ['text', 'image', 'video', 'file'],
  );
  assert.deepEqual(body.providers.zhipu.models[0].outputModalities, ['text']);
  assert.equal(JSON.stringify(body).includes('zhipu-secret'), false);
});

test('lists models with a caller-supplied Bailian key without echoing it', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    called.push({ url: String(url), headers: init.headers });
    if (String(url).includes('/permissions')) {
      return Response.json({
        success: true,
        output: {
          total: 1,
          page_no: 1,
          page_size: 200,
          permissions: [{
            model: 'qwen3.8-max',
            name: 'Qwen3.8-Max',
            permissions: { inference: true },
          }, {
            model: 'qwen-image-3.0-pro',
            name: 'Qwen Image 3.0 Pro',
            permissions: { inference: true },
          }],
        },
      });
    }
    return bailianModelResponse();
  };

  const response = await onRequestPost(postContext({
    provider: 'qwen',
    apiKey: 'sk-personal-bailian-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    called[0].headers.Authorization,
    'Bearer sk-personal-bailian-key',
  );
  assert.deepEqual(
    body.providers.qwen.models.map((model) => model.id),
    ['qwen3.8-max'],
  );
  assert.equal(JSON.stringify(body).includes('sk-personal-bailian-key'), false);
});

test('lists OpenAI models with the entered personal key', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    called.push({ url: String(url), headers: init.headers });
    return Response.json({
      object: 'list',
      data: [
        { id: 'gpt-5.1', object: 'model', owned_by: 'openai' },
        { id: 'text-embedding-3-large', object: 'model', owned_by: 'openai' },
      ],
    });
  };

  const response = await onRequestPost(postContext({
    provider: 'openai',
    apiKey: 'sk-personal-openai-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(called[0].url, 'https://api.openai.com/v1/models');
  assert.equal(
    called[0].headers.Authorization,
    'Bearer sk-personal-openai-key',
  );
  assert.deepEqual(
    body.providers.openai.models.map((model) => model.id),
    ['gpt-5.1'],
  );
  assert.equal(JSON.stringify(body).includes('sk-personal-openai-key'), false);
});

test('lists DeepSeek models with the entered personal key', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    called.push({ url: String(url), headers: init.headers });
    return Response.json({
      object: 'list',
      data: [
        { id: 'deepseek-flash', object: 'model', owned_by: 'deepseek' },
      ],
    });
  };
  const response = await onRequestPost(postContext({
    provider: 'deepseek',
    apiKey: 'sk-personal-deepseek-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(called[0].url, 'https://api.deepseek.com/models');
  assert.equal(
    called[0].headers.Authorization,
    'Bearer sk-personal-deepseek-key',
  );
  assert.deepEqual(
    body.providers.deepseek.models.map((model) => model.id),
    ['deepseek-flash'],
  );
  assert.equal(JSON.stringify(body).includes('sk-personal-deepseek-key'), false);
});

test('still lists models when permission lookup is unavailable', async () => {
  globalThis.fetch = async (url) => {
    if (String(url).includes('/permissions')) {
      return new Response('permission endpoint unavailable', { status: 503 });
    }
    return bailianModelResponse();
  };

  const response = await onRequestPost(postContext({
    provider: 'qwen',
    apiKey: 'sk-personal-bailian-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.providers.qwen.available, true);
  assert.equal(body.providers.qwen.models[0].id, 'qwen3.8-max');
  assert.match(body.providers.qwen.message, /503/);
});

test('lists and paginates Gemini generateContent models', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    const parsed = new URL(String(url));
    called.push({ url: parsed, headers: init.headers });
    if (!parsed.searchParams.get('pageToken')) {
      return Response.json({
        models: [
          {
            name: 'models/gemini-3.8-flash',
            displayName: 'Gemini 3.8 Flash',
            inputTokenLimit: 1048576,
            outputTokenLimit: 65536,
            supportedGenerationMethods: ['generateContent', 'countTokens'],
          },
          {
            name: 'models/gemini-3.8-flash-image',
            displayName: 'Gemini 3.8 Flash Image',
            inputTokenLimit: 1048576,
            outputTokenLimit: 65536,
            supportedGenerationMethods: ['generateContent'],
          },
          {
            name: 'models/gemini-2.5-pro',
            displayName: 'Gemini 2.5 Pro',
            inputTokenLimit: 1048576,
            outputTokenLimit: 65536,
            supportedGenerationMethods: ['generateContent'],
          },
          {
            name: 'models/gemini-embedding-2',
            displayName: 'Gemini Embedding 2',
            inputTokenLimit: 2048,
            outputTokenLimit: 1,
            supportedGenerationMethods: ['embedContent'],
          },
        ],
        nextPageToken: 'next-page',
      });
    }
    return Response.json({
      models: [{
        name: 'models/gemini-3.8-pro',
        displayName: 'Gemini 3.8 Pro',
        inputTokenLimit: 2097152,
        outputTokenLimit: 65536,
        supportedGenerationMethods: ['generateContent'],
      }],
    });
  };

  const response = await onRequestGet(context({
    GEMINI_API_KEY: 'gemini-secret',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(called.length, 2);
  assert.equal(
    called[0].url.pathname,
    '/v1beta/models',
  );
  assert.equal(called[0].url.searchParams.get('pageSize'), '1000');
  assert.equal(called[1].url.searchParams.get('pageToken'), 'next-page');
  assert.equal(called[0].headers['x-goog-api-key'], 'gemini-secret');
  assert.deepEqual(
    body.providers.gemini.models.map((model) => model.id),
    ['gemini-3.8-flash', 'gemini-3.8-pro'],
  );
  assert.deepEqual(
    body.providers.gemini.models[0].inputModalities,
    ['text', 'image'],
  );
  assert.equal(body.providers.gemini.models[0].contextWindow, 1048576);
  assert.equal(body.providers.gemini.models[0].maxOutputTokens, 65536);
  assert.equal(JSON.stringify(body).includes('gemini-secret'), false);
});

test('lists Gemini models with an entered personal key', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    called.push({ url: String(url), headers: init.headers });
    return Response.json({
      models: [{
        name: 'models/gemini-3.8-flash',
        displayName: 'Gemini 3.8 Flash',
        inputTokenLimit: 1048576,
        outputTokenLimit: 65536,
        supportedGenerationMethods: ['generateContent'],
      }],
    });
  };

  const response = await onRequestPost(postContext({
    provider: 'gemini',
    apiKey: 'AIza-personal-gemini-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    called[0].url,
    'https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000',
  );
  assert.equal(called[0].headers['x-goog-api-key'], 'AIza-personal-gemini-key');
  assert.equal(body.providers.gemini.models[0].id, 'gemini-3.8-flash');
  assert.equal(
    JSON.stringify(body).includes('AIza-personal-gemini-key'),
    false,
  );
});

test('uses the direct model catalog when the Gateway catalog fails', async () => {
  const called = [];
  globalThis.fetch = async (url, init) => {
    called.push({ url: String(url), headers: init.headers });
    if (String(url).includes('gateway.ai.cloudflare.com')) {
      return Response.json(
        { error: { message: 'Gateway unavailable' } },
        { status: 503 },
      );
    }
    return Response.json({
      data: [{
        id: 'gpt-5.5',
        object: 'model',
        owned_by: 'openai',
      }],
    });
  };

  const response = await onRequestGet(context({
    OPENAI_API_KEY: 'direct-openai-key',
    AI_GATEWAY_BYOK_PROVIDERS: 'openai',
    CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID: 'account-id',
    CLOUDFLARE_AI_GATEWAY_TOKEN: 'gateway-token',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(called.length, 2);
  assert.equal(
    called[0].url,
    'https://gateway.ai.cloudflare.com/v1/account-id/default/' +
      'openai/models',
  );
  assert.equal(called[0].headers['cf-aig-authorization'], 'Bearer gateway-token');
  assert.equal(called[0].headers.Authorization, undefined);
  assert.equal(called[1].url, 'https://api.openai.com/v1/models');
  assert.equal(called[1].headers.Authorization, 'Bearer direct-openai-key');
  assert.equal(body.providers.openai.routing, 'direct');
  assert.equal(body.providers.openai.source, 'OpenAI');
  assert.equal(
    body.providers.openai.fallbackFrom,
    'Cloudflare AI Gateway · OpenAI BYOK',
  );
  assert.match(body.providers.openai.fallbackReason, /Gateway unavailable/);
});
