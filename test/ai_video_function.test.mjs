import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import {
  onRequestGet,
  onRequestPost,
} from '../functions/api/ai/video.js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function postContext(body, env = {}) {
  return {
    request: new Request('https://agent.example.com/api/ai/video', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer seller-session',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(body),
    }),
    env: { ZHIPU_API_KEY: 'zhipu-key', ...env },
  };
}

function getContext(taskId, env = {}) {
  return {
    request: new Request(
      `https://agent.example.com/api/ai/video?taskId=${taskId}`,
      { headers: { Authorization: 'Bearer seller-session' } },
    ),
    env: { ZHIPU_API_KEY: 'zhipu-key', ...env },
  };
}

test('submits text-to-video and first/last-frame generation to Zhipu', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers, body: JSON.parse(init.body) });
    return Response.json({
      id: 'video-task-1',
      request_id: 'request-1',
      task_status: 'PROCESSING',
    });
  };

  const response = await onRequestPost(
    postContext({
      prompt: 'Slow camera orbit around the product.',
      imageUrls: [
        'https://cdn.example.com/first.jpg',
        'https://cdn.example.com/last.jpg',
      ],
      quality: 'speed',
      withAudio: false,
      size: '1280x720',
      fps: 60,
    }),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://open.bigmodel.cn/api/paas/v4/videos/generations',
  );
  assert.equal(calls[0].headers.Authorization, 'Bearer zhipu-key');
  assert.deepEqual(calls[0].body, {
    model: 'cogvideox-3',
    prompt: 'Slow camera orbit around the product.',
    quality: 'speed',
    with_audio: false,
    size: '1280x720',
    fps: 60,
    image_url: [
      'https://cdn.example.com/first.jpg',
      'https://cdn.example.com/last.jpg',
    ],
  });
  assert.equal(body.taskId, 'video-task-1');
  assert.equal(body.status, 'RUNNING');
  assert.equal(body.requestId, 'request-1');
  assert.equal(JSON.stringify(body).includes('zhipu-key'), false);
});

test('queries async video results and normalizes URLs', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers });
    return Response.json({
      model: 'cogvideox-3',
      task_status: 'SUCCESS',
      request_id: 'request-2',
      video_result: [
        {
          url: 'https://cdn.bigmodel.cn/video.mp4',
          cover_image_url: 'https://cdn.bigmodel.cn/cover.jpg',
        },
      ],
    });
  };

  const response = await onRequestGet(getContext('video-task-2'));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://open.bigmodel.cn/api/paas/v4/async-result/video-task-2',
  );
  assert.equal(body.status, 'SUCCEEDED');
  assert.deepEqual(body.urls, ['https://cdn.bigmodel.cn/video.mp4']);
  assert.deepEqual(body.coverUrls, ['https://cdn.bigmodel.cn/cover.jpg']);
});

test('validates prompt, image count, frame rate and seller session', async () => {
  let called = false;
  globalThis.fetch = async () => {
    called = true;
    return Response.json({});
  };

  for (const body of [
    { prompt: '' },
    { prompt: 'a'.repeat(513) },
    {
      prompt: 'animate',
      imageUrls: ['https://a.example/1.png', 'https://a.example/2.png', 'https://a.example/3.png'],
    },
    { prompt: 'animate', fps: 24 },
  ]) {
    const response = await onRequestPost(postContext(body));
    assert.equal(response.status, 400);
  }
  const unauthorized = await onRequestPost({
    ...postContext({ prompt: 'animate' }),
    request: new Request('https://agent.example.com/api/ai/video', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ prompt: 'animate' }),
    }),
  });
  assert.equal(unauthorized.status, 401);
  assert.equal(called, false);
});
