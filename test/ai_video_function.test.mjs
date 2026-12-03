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
    env: {
      OPENAI_API_KEY: 'openai-key',
      DASHSCOPE_API_KEY: 'dashscope-key',
      ZHIPU_API_KEY: 'zhipu-key',
      GEMINI_API_KEY: 'gemini-key',
      ...env,
    },
  };
}

function getContext(taskId, provider, env = {}) {
  return {
    request: new Request(
      `https://agent.example.com/api/ai/video?taskId=${taskId}&provider=${provider}`,
      { headers: { Authorization: 'Bearer seller-session' } },
    ),
    env: {
      OPENAI_API_KEY: 'openai-key',
      DASHSCOPE_API_KEY: 'dashscope-key',
      ZHIPU_API_KEY: 'zhipu-key',
      GEMINI_API_KEY: 'gemini-key',
      ...env,
    },
  };
}

test('submits first/last-frame generation to Zhipu', async () => {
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
      provider: 'zhipu',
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
    duration: 5,
    image_url: [
      'https://cdn.example.com/first.jpg',
      'https://cdn.example.com/last.jpg',
    ],
  });
  assert.equal(body.provider, 'zhipu');
  assert.equal(body.taskId, 'video-task-1');
  assert.equal(body.status, 'RUNNING');
  assert.equal(body.requestId, 'request-1');
  assert.equal(JSON.stringify(body).includes('zhipu-key'), false);
});

test('submits text-to-video to Qwen with DashScope async protocol', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers, body: JSON.parse(init.body) });
    return Response.json({
      request_id: 'qwen-request',
      output: { task_id: 'qwen-task', task_status: 'PENDING' },
    });
  };

  const response = await onRequestPost(
    postContext({
      provider: 'qwen',
      prompt: 'Clean studio product turntable.',
      size: '1280x720',
      duration: 8,
      withAudio: false,
    }),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/api/v1/services/aigc/video-generation/video-synthesis',
  );
  assert.equal(calls[0].headers.Authorization, 'Bearer dashscope-key');
  assert.equal(calls[0].headers['X-DashScope-Async'], 'enable');
  assert.deepEqual(calls[0].body, {
    model: 'wan2.6-t2v',
    input: { prompt: 'Clean studio product turntable.' },
    parameters: {
      size: '1280*720',
      duration: 8,
      prompt_extend: true,
      shot_type: 'single',
      watermark: false,
    },
  });
  assert.equal(body.provider, 'qwen');
  assert.equal(body.taskId, 'qwen-task');
  assert.equal(body.status, 'RUNNING');
});

test('submits image-to-video to Qwen with first-frame image', async () => {
  let captured;
  globalThis.fetch = async (url, init) => {
    captured = { url, headers: init.headers, body: JSON.parse(init.body) };
    return Response.json({
      output: { task_id: 'qwen-image-task', task_status: 'RUNNING' },
    });
  };

  const response = await onRequestPost(
    postContext({
      provider: 'qwen',
      prompt: 'Animate the product.',
      imageUrls: ['https://cdn.example.com/product.png'],
      size: '1920x1080',
      duration: 10,
    }),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(captured.body.model, 'wan2.6-i2v-flash');
  assert.deepEqual(captured.body.input, {
    prompt: 'Animate the product.',
    img_url: 'https://cdn.example.com/product.png',
  });
  assert.equal(captured.body.parameters.resolution, '1080P');
  assert.equal(captured.body.parameters.audio, true);
  assert.equal(body.provider, 'qwen');
  assert.equal(body.taskId, 'qwen-image-task');
});

test('submits OpenAI Sora video with a reference image upload', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers, body: init.body });
    if (calls.length === 1) {
      return new Response(new Uint8Array([137, 80, 78, 71]), {
        headers: { 'Content-Type': 'image/png' },
      });
    }
    return Response.json({
      id: 'openai-video-task',
      status: 'queued',
      model: 'sora-2',
    });
  };

  const response = await onRequestPost(
    postContext({
      provider: 'openai',
      prompt: 'Slow product orbit with studio lighting.',
      imageUrls: ['https://cdn.example.com/product.png'],
      size: '1920x1080',
      duration: 8,
    }),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(calls[0].url, 'https://cdn.example.com/product.png');
  assert.equal(calls[1].url, 'https://api.openai.com/v1/videos');
  assert.equal(calls[1].headers.Authorization, 'Bearer openai-key');
  assert.ok(calls[1].body instanceof FormData);
  assert.equal(calls[1].body.get('model'), 'sora-2');
  assert.equal(
    calls[1].body.get('prompt'),
    'Slow product orbit with studio lighting.',
  );
  assert.equal(calls[1].body.get('size'), '1280x720');
  assert.equal(calls[1].body.get('seconds'), '8');
  assert.ok(calls[1].body.get('input_reference') instanceof Blob);
  assert.equal(body.provider, 'openai');
  assert.equal(body.taskId, 'openai-video-task');
  assert.equal(body.status, 'PENDING');
});

test('queries Qwen task URLs', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers });
    if (calls.length === 2) {
      return new Response(new Uint8Array([4, 5, 6]), {
        headers: { 'Content-Type': 'video/mp4' },
      });
    }
    return Response.json({
      request_id: 'qwen-query',
      output: {
        task_id: 'qwen-task-2',
        task_status: 'SUCCEEDED',
        video_url: 'https://dashscope-result.example/product.mp4',
        cover_url: 'https://dashscope-result.example/cover.jpg',
      },
    });
  };

  const response = await onRequestGet(
    getContext('qwen-task-2', 'qwen'),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://dashscope.aliyuncs.com/api/v1/tasks/qwen-task-2',
  );
  assert.equal(calls[0].headers.Authorization, 'Bearer dashscope-key');
  assert.equal(body.provider, 'qwen');
  assert.equal(body.status, 'SUCCEEDED');
  assert.deepEqual(body.urls, [
    'https://dashscope-result.example/product.mp4',
  ]);
  assert.deepEqual(body.coverUrls, [
    'https://dashscope-result.example/cover.jpg',
  ]);
  assert.deepEqual(body.video, { base64: 'BAUG', mimeType: 'video/mp4' });
});

test('queries OpenAI task and downloads completed video bytes', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, headers: init.headers });
    if (calls.length === 1) {
      return Response.json({
        id: 'openai-video-task',
        model: 'sora-2',
        status: 'completed',
      });
    }
    return new Response(new Uint8Array([1, 2, 3]), {
      headers: { 'Content-Type': 'video/mp4' },
    });
  };

  const response = await onRequestGet(
    getContext('openai-video-task', 'openai'),
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(
    calls[0].url,
    'https://api.openai.com/v1/videos/openai-video-task',
  );
  assert.equal(
    calls[1].url,
    'https://api.openai.com/v1/videos/openai-video-task/content',
  );
  assert.equal(calls[1].headers.Authorization, 'Bearer openai-key');
  assert.equal(body.provider, 'openai');
  assert.equal(body.status, 'SUCCEEDED');
  assert.deepEqual(body.video, { base64: 'AQID', mimeType: 'video/mp4' });
});

test('queries normalized Zhipu async results', async () => {
  let calls = 0;
  globalThis.fetch = async () => {
    calls += 1;
    if (calls === 2) {
      return new Response(new Uint8Array([7, 8, 9]), {
        headers: { 'Content-Type': 'video/mp4' },
      });
    }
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

  const response = await onRequestGet(getContext('video-task-2', 'zhipu'));
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.provider, 'zhipu');
  assert.equal(body.status, 'SUCCEEDED');
  assert.deepEqual(body.urls, ['https://cdn.bigmodel.cn/video.mp4']);
  assert.deepEqual(body.coverUrls, ['https://cdn.bigmodel.cn/cover.jpg']);
  assert.deepEqual(body.video, { base64: 'BwgJ', mimeType: 'video/mp4' });
});

test('validates prompt, reference count, provider and seller session', async () => {
  let called = false;
  globalThis.fetch = async () => {
    called = true;
    return Response.json({});
  };

  for (const body of [
    { prompt: '', provider: 'openai' },
    { prompt: 'a'.repeat(513), provider: 'openai' },
    {
      prompt: 'animate',
      provider: 'openai',
      imageUrls: [
        'https://a.example/1.png',
        'https://a.example/2.png',
      ],
    },
    { prompt: 'animate', provider: 'deepseek' },
    { prompt: 'animate', provider: 'zhipu', fps: 24 },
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

test('submits Gemini Veo image-to-video and queries the operation', async () => {
  const submitCalls = [];
  globalThis.fetch = async (url, init = {}) => {
    submitCalls.push({ url: String(url), init });
    if (String(url) === 'https://cdn.example.com/product.jpg') {
      return new Response(new Uint8Array([1, 2, 3]), {
        headers: { 'Content-Type': 'image/jpeg' },
      });
    }
    return Response.json({
      name: 'models/veo-3.1-fast-generate-preview/operations/abc123',
      done: false,
    });
  };

  const submitted = await onRequestPost(
    postContext({
      provider: 'gemini',
      prompt: 'Slow studio product orbit.',
      imageUrls: ['https://cdn.example.com/product.jpg'],
      size: '1280x720',
      duration: 8,
    }),
  );
  const submittedBody = await submitted.json();

  assert.equal(submitted.status, 200);
  assert.equal(submitCalls.length, 2);
  assert.equal(
    submitCalls[1].url,
    'https://generativelanguage.googleapis.com/v1beta/models/' +
      'veo-3.1-fast-generate-preview:predictLongRunning',
  );
  assert.equal(submitCalls[1].init.headers['x-goog-api-key'], 'gemini-key');
  assert.deepEqual(JSON.parse(submitCalls[1].init.body), {
    instances: [{
      prompt: 'Slow studio product orbit.',
      image: {
        bytesBase64Encoded: 'AQID',
        mimeType: 'image/jpeg',
      },
    }],
    parameters: {
      aspectRatio: '16:9',
      durationSeconds: 8,
      resolution: '720p',
    },
  });
  assert.equal(submittedBody.provider, 'gemini');
  assert.equal(
    submittedBody.taskId,
    'models/veo-3.1-fast-generate-preview/operations/abc123',
  );
  assert.equal(submittedBody.status, 'RUNNING');

  const queryCalls = [];
  globalThis.fetch = async (url, init = {}) => {
    queryCalls.push({ url: String(url), init });
    if (queryCalls.length === 1) {
      return Response.json({
        name: 'models/veo-3.1-fast-generate-preview/operations/abc123',
        done: true,
        response: {
          generateVideoResponse: {
            generatedSamples: [{
              video: {
                uri: 'https://generativelanguage.googleapis.com/download/video',
              },
            }],
          },
        },
      });
    }
    return new Response(new Uint8Array([4, 5, 6]), {
      headers: { 'Content-Type': 'video/mp4' },
    });
  };

  const operation =
    'models/veo-3.1-fast-generate-preview/operations/abc123';
  const queryContext = getContext(encodeURIComponent(operation), 'gemini');
  const queried = await onRequestGet(queryContext);
  const queriedBody = await queried.json();

  assert.equal(queried.status, 200);
  assert.equal(
    queryCalls[0].url,
    'https://generativelanguage.googleapis.com/v1beta/' + operation,
  );
  assert.equal(queryCalls[0].init.headers['x-goog-api-key'], 'gemini-key');
  assert.equal(
    queryCalls[1].init.headers['x-goog-api-key'],
    'gemini-key',
  );
  assert.equal(queriedBody.provider, 'gemini');
  assert.equal(queriedBody.status, 'SUCCEEDED');
  assert.deepEqual(queriedBody.video, {
    base64: 'BAUG',
    mimeType: 'video/mp4',
  });
});

test('falls back to direct OpenAI video submission when Gateway fails', async () => {
  const calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), headers: init.headers });
    if (String(url).includes('gateway.ai.cloudflare.com')) {
      return Response.json(
        { error: { message: 'Gateway unavailable' } },
        { status: 503 },
      );
    }
    return Response.json({
      id: 'direct-video-task',
      status: 'queued',
      model: 'sora-2',
    });
  };

  const response = await onRequestPost(
    postContext(
      {
        provider: 'openai',
        prompt: 'Slow studio product orbit.',
        size: '1280x720',
        duration: 8,
      },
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
    'https://gateway.ai.cloudflare.com/v1/account-id/default/openai/videos',
  );
  assert.equal(calls[0].headers['cf-aig-authorization'], 'Bearer gateway-token');
  assert.equal(calls[0].headers.Authorization, undefined);
  assert.equal(calls[1].url, 'https://api.openai.com/v1/videos');
  assert.equal(calls[1].headers.Authorization, 'Bearer openai-key');
  assert.equal(body.provider, 'openai');
  assert.equal(body.taskId, 'direct-video-task');
  assert.equal(body.upstream, 'OpenAI 直连');
  assert.equal(
    body.fallbackFrom,
    'Cloudflare AI Gateway · OpenAI BYOK',
  );
  assert.equal(body.fallbackUsed, true);
});
