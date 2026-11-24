import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestGet } from '../functions/api/ai/models.js';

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
    ['gpt-5.1'],
  );
  assert.equal(body.providers.deepseek.models[0].id, 'deepseek-flash');
  assert.equal(body.providers.deepseek.models[0].displayName, 'DeepSeek Flash');
  assert.deepEqual(
    body.providers.deepseek.models[0].inputModalities,
    ['text', 'image'],
  );
  assert.equal(JSON.stringify(body).includes('openai-key'), false);
});

test('uses AI Gateway model discovery before direct provider keys', async () => {
  const called = [];
  globalThis.fetch = async (url) => {
    called.push(url);
    return Response.json({
      data: [{ id: 'gateway-model', object: 'model', owned_by: 'provider' }],
    });
  };

  const response = await onRequestGet(context({
    CF_AIG_ACCOUNT_ID: 'account',
    CF_AIG_GATEWAY_ID: 'gateway',
    CF_AIG_AUTHORIZATION: 'gateway-token',
    OPENAI_API_KEY: 'direct-key',
    DEEPSEEK_API_KEY: 'direct-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.providers.openai.source, 'AI Gateway BYOK');
  assert.equal(
    called.every((url) => url.startsWith('https://gateway.ai.cloudflare.com')),
    true,
  );
});

test('reports missing model credentials and requires a seller session', async () => {
  const missing = await onRequestGet(context({}));
  const missingBody = await missing.json();
  assert.equal(missing.status, 200);
  assert.equal(missingBody.providers.openai.available, false);
  assert.equal(missingBody.providers.deepseek.available, false);

  const unauthorized = await onRequestGet(
    context({}, { Authorization: '' }),
  );
  assert.equal(unauthorized.status, 401);
});
