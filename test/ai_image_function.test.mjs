import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestPost } from '../functions/api/ai/image.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function context(body) {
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
