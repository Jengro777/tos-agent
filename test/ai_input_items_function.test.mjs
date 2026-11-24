import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestGet } from '../functions/api/ai/input-items.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function context(query, headers = {}) {
  return {
    request: new Request(
      `https://agent.example.com/api/ai/input-items?${query}`,
      {
        headers: {
          Authorization: 'Bearer seller-session',
          ...headers,
        },
      },
    ),
    env: { DASHSCOPE_API_KEY: 'bailian-key' },
  };
}

test('lists stored Bailian response input items with pagination', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), headers: init.headers });
    return Response.json({
      created_at: 1778674066000,
      data: [{
        id: 'msg_1',
        role: 'user',
        type: 'message',
        content: [{ type: 'input_text', text: 'Hello' }],
      }],
      first_id: 'msg_1',
      last_id: 'msg_1',
      has_more: false,
      id: 'resp_1',
      model: 'qwen3.8-max',
    });
  };

  const response = await onRequestGet(
    context('responseId=resp_1&limit=10&order=asc&after=msg_0'),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/compatible-mode/v1/responses/resp_1/input_items?limit=10&order=asc&after=msg_0',
  );
  assert.equal(calls[0].headers.Authorization, 'Bearer bailian-key');
  assert.equal(body.provider, 'qwen');
  assert.equal(body.result.data[0].id, 'msg_1');
});

test('rejects malformed response IDs and unauthorized callers', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    return Response.json({});
  };

  const malformed = await onRequestGet(context('responseId=../secret'));
  assert.equal(malformed.status, 400);
  const unauthorized = await onRequestGet(
    context('responseId=resp_1', { Authorization: '' }),
  );
  assert.equal(unauthorized.status, 401);
  assert.equal(calls, 0);
});
