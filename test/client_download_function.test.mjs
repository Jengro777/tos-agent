import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import { onRequestGet } from '../functions/api/client-download/[[path]].js';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function latestRequest() {
  return new Request(
    'https://download.example.com/api/client-download/latest',
  );
}

test('returns 503 instead of throwing when GITHUB_TOKEN is missing', async () => {
  for (const path of [['latest'], ['v1.2.3', 'windows']]) {
    const response = await onRequestGet({
      request: latestRequest(),
      env: {},
      params: { path },
    });

    assert.equal(response.status, 503);
    assert.deepEqual(await response.json(), {
      error: '客户端下载服务尚未配置 GitHub 访问凭据',
    });
  }
});

test('returns 502 instead of throwing when GitHub rejects the request', async () => {
  globalThis.fetch = async () =>
    new Response(JSON.stringify({ message: 'Not Found' }), {
      status: 404,
      headers: { 'Content-Type': 'application/json' },
    });

  const response = await onRequestGet({
    request: latestRequest(),
    env: { GITHUB_TOKEN: 'test-token' },
    params: { path: ['latest'] },
  });

  assert.equal(response.status, 502);
  assert.deepEqual(await response.json(), {
    error: '获取 GitHub 客户端版本失败',
  });
});

test('sends the headers required by the GitHub REST API', async () => {
  let request;
  globalThis.fetch = async (url, init) => {
    request = { url, init };
    return new Response(JSON.stringify([]), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  };

  const response = await onRequestGet({
    request: latestRequest(),
    env: { GITHUB_TOKEN: 'test-token' },
    params: { path: ['latest'] },
  });

  assert.equal(response.status, 404);
  assert.equal(
    request.url,
    'https://api.github.com/repos/Jengro777/tos-agent/releases?per_page=20',
  );
  assert.deepEqual(request.init.headers, {
    Accept: 'application/vnd.github+json',
    Authorization: 'Bearer test-token',
    'User-Agent': 'tospino-agent-client-download',
    'X-GitHub-Api-Version': '2022-11-28',
  });
});

test('returns the latest complete release manifest', async () => {
  const assetNames = {
    windows: 'tospino-agent-v1.2.3-windows-amd64-setup.exe',
    'macos-amd64': 'tospino-agent-v1.2.3-macos-amd64.zip',
    'macos-arm64': 'tospino-agent-v1.2.3-macos-arm64.zip',
    linux: 'tospino-agent_1.2.3_amd64.deb',
  };
  globalThis.fetch = async () =>
    new Response(
      JSON.stringify([
        {
          tag_name: 'v1.2.3',
          published_at: '2026-11-17T00:00:00Z',
          draft: false,
          prerelease: false,
          assets: Object.entries(assetNames).map(([platform, name]) => ({
            name,
            size: 1024,
            state: 'uploaded',
            url: `https://api.github.com/assets/${platform}`,
          })),
        },
      ]),
      {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      },
    );

  const response = await onRequestGet({
    request: latestRequest(),
    env: { GITHUB_TOKEN: 'test-token' },
    params: { path: ['latest'] },
  });
  const manifest = await response.json();

  assert.equal(response.status, 200);
  assert.equal(manifest.tag, 'v1.2.3');
  assert.deepEqual(Object.keys(manifest.assets).sort(), [
    'linux',
    'macos-amd64',
    'macos-arm64',
    'windows',
  ]);
  assert.equal(
    manifest.assets.windows.downloadUrl,
    'https://download.example.com/api/client-download/v1.2.3/windows',
  );
});
