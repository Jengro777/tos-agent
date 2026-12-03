import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestGet } from '../functions/api/ai/balance.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function context(env, headers = {}) {
  return {
    request: new Request('https://agent.example.com/api/ai/balance', {
      headers: {
        Authorization: 'Bearer seller-session',
        ...headers,
      },
    }),
    env,
  };
}

test('returns the supported DeepSeek balance without exposing credentials', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers });
    return Response.json({
      is_available: true,
      balance_infos: [{
        currency: 'CNY',
        total_balance: '110.00',
        granted_balance: '10.00',
        topped_up_balance: '100.00',
      }],
    });
  };

  const response = await onRequestGet(context({
    DEEPSEEK_API_KEY: 'deepseek-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 1);
  assert.equal(body.balances.openai.available, false);
  assert.equal(body.balances.openai.source, 'OpenAI');
  assert.match(body.balances.openai.message, /余额查询接口/);
  assert.equal(body.balances.deepseek.available, true);
  assert.equal(body.balances.deepseek.sufficient, true);
  assert.deepEqual(body.balances.deepseek.balances, [{
    currency: 'CNY',
    amount: 110,
    grantedAmount: 10,
    toppedUpAmount: 100,
  }]);
  assert.equal(JSON.stringify(body).includes('deepseek-key'), false);
});

test('reports missing balance credentials without failing the endpoint', async () => {
  const response = await onRequestGet(context({}));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.balances.openai.available, false);
  assert.match(body.balances.openai.message, /OpenAI/);
  assert.equal(body.balances.deepseek.available, false);
  assert.match(body.balances.deepseek.message, /DEEPSEEK_API_KEY/);
});

test('does not call an external OpenAI billing service', async () => {
  const calls = [];
  globalThis.fetch = async (url) => {
    calls.push(String(url));
    return Response.json({
      is_available: true,
      balance_infos: [],
    });
  };

  const response = await onRequestGet(context({ DEEPSEEK_API_KEY: 'key' }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.balances.openai.available, false);
  assert.equal(calls.length, 1);
  assert.equal(calls[0], 'https://api.deepseek.com/user/balance');
});

test('requires an authenticated seller session', async () => {
  const response = await onRequestGet(context({}, { Authorization: '' }));
  assert.equal(response.status, 401);
});
