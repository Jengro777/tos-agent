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

test('returns Cloudflare and DeepSeek balances without exposing credentials', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers });
    if (url.includes('api.cloudflare.com')) {
      return Response.json({
        success: true,
        result: { balance: 1250.5 },
      });
    }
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
    CF_AIG_ACCOUNT_ID: 'account-id',
    CF_AIG_AUTHORIZATION: 'cloudflare-token',
    DEEPSEEK_API_KEY: 'deepseek-key',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls.length, 2);
  assert.equal(body.balances.openai.available, true);
  assert.equal(body.balances.openai.source, 'Cloudflare AI Gateway');
  assert.deepEqual(body.balances.openai.balances, [
    { currency: 'USD', amount: 12.505 },
  ]);
  assert.equal(body.balances.deepseek.available, true);
  assert.equal(body.balances.deepseek.sufficient, true);
  assert.deepEqual(body.balances.deepseek.balances, [{
    currency: 'CNY',
    amount: 110,
    grantedAmount: 10,
    toppedUpAmount: 100,
  }]);
  assert.equal(
    JSON.stringify(body).includes('cloudflare-token'),
    false,
  );
  assert.equal(JSON.stringify(body).includes('deepseek-key'), false);
});

test('reports missing balance credentials without failing the endpoint', async () => {
  const response = await onRequestGet(context({}));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.balances.openai.available, false);
  assert.match(body.balances.openai.message, /Cloudflare AI Gateway/);
  assert.equal(body.balances.deepseek.available, false);
  assert.match(body.balances.deepseek.message, /DEEPSEEK_API_KEY/);
});

test('explains Cloudflare API authentication failures', async () => {
  globalThis.fetch = async (url) => {
    if (String(url).includes('api.cloudflare.com')) {
      return Response.json({ error: 'Authentication error' }, { status: 401 });
    }
    return Response.json({
      is_available: true,
      balance_infos: [],
    });
  };

  const response = await onRequestGet(context({
    CF_AIG_ACCOUNT_ID: 'account-id',
    CF_AIG_AUTHORIZATION: 'gateway-token',
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.balances.openai.available, false);
  assert.match(body.balances.openai.message, /CF_BILLING_API_TOKEN/);
  assert.match(body.balances.openai.message, /AI Gateway Read/);
});

test('requires an authenticated seller session', async () => {
  const response = await onRequestGet(context({}, { Authorization: '' }));
  assert.equal(response.status, 401);
});
