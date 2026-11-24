import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import {
  onRequestGet,
  onRequestPost,
} from '../functions/api/ai/image-task.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function postContext(body) {
  return {
    request: new Request('https://agent.example.com/api/ai/image-task', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer seller-session',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(body),
    }),
    env: {
      DASHSCOPE_API_KEY: 'bailian-key',
      QWEN_IMAGE_MODEL: 'qwen-image-3.0-pro',
    },
  };
}

function getContext(query) {
  return {
    request: new Request(
      `https://agent.example.com/api/ai/image-task?${query}`,
      { headers: { Authorization: 'Bearer seller-session' } },
    ),
    env: {
      DASHSCOPE_API_KEY: 'bailian-key',
      QWEN_IMAGE_MODEL: 'qwen-image-3.0-pro',
    },
  };
}

test('submits a Bailian asynchronous text-to-image task', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, init, body: JSON.parse(init.body) });
    return Response.json({
      request_id: 'request-1',
      output: {
        task_id: 'task-1',
        task_status: 'PENDING',
      },
    });
  };

  const response = await onRequestPost(postContext({
    prompt: 'A minimal product poster',
    size: '1024*1024',
    n: 1,
  }));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/api/v1/services/aigc/image-generation/generation',
  );
  assert.equal(calls[0].init.headers['X-DashScope-Async'], 'enable');
  assert.equal(calls[0].body.model, 'qwen-image-3.0-pro');
  assert.equal(calls[0].body.input.messages[0].content[0].text, 'A minimal product poster');
  assert.equal(body.taskId, 'task-1');
  assert.equal(body.status, 'PENDING');
});

test('queries a completed task and downloads its image as base64', async () => {
  const calls = [];
  globalThis.fetch = async (url) => {
    calls.push(String(url));
    if (String(url).includes('/api/v1/tasks/')) {
      return Response.json({
        request_id: 'request-2',
        output: {
          task_id: 'task-2',
          task_status: 'SUCCEEDED',
          results: [{
            url: 'https://result.example.com/image.png',
            actual_prompt: 'A refined prompt',
          }],
        },
      });
    }
    return new Response(new Uint8Array([1, 2, 3]), {
      headers: { 'Content-Type': 'image/png' },
    });
  };

  const response = await onRequestGet(getContext('taskId=task-2'));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0],
    'https://dashscope.aliyuncs.com/api/v1/tasks/task-2',
  );
  assert.equal(body.status, 'SUCCEEDED');
  assert.deepEqual(body.urls, ['https://result.example.com/image.png']);
  assert.equal(body.image.base64, 'AQID');
  assert.equal(body.image.revisedPrompt, 'A refined prompt');
});
