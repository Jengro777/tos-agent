const repositoryDefaults = {
  owner: 'Jengro777',
  repo: 'tos-agent',
};

const githubUserAgent = 'tospino-agent-client-download';

export const clientPlatforms = Object.freeze({
  windows: {
    assetPattern: /^tospino-agent-v.+-windows-amd64-setup\.exe$/,
  },
  'macos-amd64': {
    assetPattern: /^tospino-agent-v.+-macos-amd64\.zip$/,
  },
  'macos-arm64': {
    assetPattern: /^tospino-agent-v.+-macos-arm64\.zip$/,
  },
  linux: {
    assetPattern: /^tospino-agent_.+_amd64\.deb$/,
  },
});

const requiredPlatforms = Object.keys(clientPlatforms);

function isUploadedAsset(asset) {
  return (
    asset?.state === 'uploaded' &&
    Number.isFinite(Number(asset.size)) &&
    Number(asset.size) > 0
  );
}

export function selectLatestCompleteRelease(releases) {
  for (const release of releases ?? []) {
    if (release?.draft || release?.prerelease) continue;
    const assets = {};
    for (const platform of requiredPlatforms) {
      const asset = (release.assets ?? []).find(
        (candidate) =>
          isUploadedAsset(candidate) &&
          clientPlatforms[platform].assetPattern.test(candidate?.name ?? ''),
      );
      if (!asset) break;
      assets[platform] = asset;
    }
    if (Object.keys(assets).length === requiredPlatforms.length) {
      return { release, assets };
    }
  }
  return null;
}

function repository(env) {
  return {
    owner: env.GITHUB_OWNER || repositoryDefaults.owner,
    repo: env.GITHUB_REPO || repositoryDefaults.repo,
  };
}

function githubHeaders(env, accept = 'application/vnd.github+json') {
  if (!env.GITHUB_TOKEN) {
    throw new Error('GITHUB_TOKEN is not configured');
  }
  return {
    Accept: accept,
    Authorization: `Bearer ${env.GITHUB_TOKEN}`,
    'User-Agent': githubUserAgent,
    'X-GitHub-Api-Version': '2022-11-28',
  };
}

async function githubRequest(env, path, accept) {
  const { owner, repo } = repository(env);
  const response = await fetch(
    `https://api.github.com/repos/${owner}/${repo}${path}`,
    {
      headers: githubHeaders(env, accept),
    },
  );
  if (!response.ok) {
    throw new Error(`GitHub API request failed with HTTP ${response.status}`);
  }
  return response;
}

function jsonResponse(payload, status = 200, cacheControl = 'no-store') {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      'Cache-Control': cacheControl,
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

function manifestResponse(selection, request) {
  const { release, assets } = selection;
  const origin = new URL(request.url).origin;
  const tag = release.tag_name;
  const manifestAssets = {};
  for (const platform of requiredPlatforms) {
    const asset = assets[platform];
    manifestAssets[platform] = {
      name: asset.name,
      size: asset.size,
      downloadUrl:
        `${origin}/api/client-download/` +
        `${encodeURIComponent(tag)}/${platform}`,
    };
  }
  return jsonResponse(
    {
      version: release.tag_name.replace(/^v/, ''),
      tag,
      publishedAt: release.published_at,
      assets: manifestAssets,
    },
    200,
    'public, max-age=60',
  );
}

async function latestManifest(env, request) {
  const response = await githubRequest(
    env,
    '/releases?per_page=20',
  );
  const selection = selectLatestCompleteRelease(await response.json());
  if (!selection) {
    return jsonResponse(
      { error: '当前没有包含全部桌面客户端的完整发布版本' },
      404,
    );
  }
  return manifestResponse(selection, request);
}

async function releaseAsset(env, request, tag, platform) {
  const response = await githubRequest(
    env,
    `/releases/tags/${encodeURIComponent(tag)}`,
  );
  const selection = selectLatestCompleteRelease([await response.json()]);
  if (!selection) {
    return jsonResponse({ error: `版本 ${tag} 的客户端安装包不完整` }, 409);
  }

  const asset = selection.assets[platform];
  const upstreamHeaders = githubHeaders(env, 'application/octet-stream');
  const range = request.headers.get('Range');
  if (range) upstreamHeaders.Range = range;

  const upstream = await fetch(asset.url, {
    headers: upstreamHeaders,
    redirect: 'follow',
  });
  if (!upstream.ok && upstream.status !== 206) {
    return jsonResponse(
      { error: `下载 GitHub 安装包失败（HTTP ${upstream.status}）` },
      502,
    );
  }

  const headers = new Headers();
  headers.set(
    'Content-Type',
    upstream.headers.get('Content-Type') || 'application/octet-stream',
  );
  headers.set(
    'Content-Disposition',
    `attachment; filename="${asset.name.replaceAll('"', '')}"`,
  );
  headers.set('Cache-Control', 'public, max-age=31536000, immutable');
  headers.set('X-Content-Type-Options', 'nosniff');
  for (const name of [
    'Content-Length',
    'Content-Range',
    'Accept-Ranges',
    'ETag',
    'Last-Modified',
  ]) {
    const value = upstream.headers.get(name);
    if (value) headers.set(name, value);
  }

  return new Response(upstream.body, {
    status: upstream.status,
    headers,
  });
}

export async function onRequestGet({ request, env, params }) {
  try {
    const parts = Array.isArray(params.path)
      ? params.path
      : [params.path].filter(Boolean);

    if (parts.length === 1 && parts[0] === 'latest') {
      return await latestManifest(env, request);
    }
    if (
      parts.length === 2 &&
      /^v[0-9A-Za-z._-]+$/.test(parts[0]) &&
      Object.hasOwn(clientPlatforms, parts[1])
    ) {
      return await releaseAsset(env, request, parts[0], parts[1]);
    }
    return jsonResponse({ error: '无效的客户端下载地址' }, 404);
  } catch (error) {
    console.error('Client download request failed:', error);
    const missingToken = error instanceof Error &&
      error.message === 'GITHUB_TOKEN is not configured';
    return jsonResponse(
      {
        error: missingToken
          ? '客户端下载服务尚未配置 GitHub 访问凭据'
          : '获取 GitHub 客户端版本失败',
      },
      missingToken ? 503 : 502,
    );
  }
}
