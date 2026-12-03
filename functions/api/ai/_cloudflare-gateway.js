const gatewayOrigin = 'https://gateway.ai.cloudflare.com/v1';

const gatewayProviders = {
  openai: {
    path: 'openai',
    label: 'OpenAI',
  },
  deepseek: {
    path: 'deepseek',
    label: 'DeepSeek',
  },
  gemini: {
    path: 'google-ai-studio',
    label: 'Google AI Studio',
  },
};

function configuredProviderNames(env) {
  const configured = (env.AI_GATEWAY_BYOK_PROVIDERS ?? '')
    .split(',')
    .map((item) => item.trim().toLowerCase())
    .filter(Boolean);
  const unsupported = configured.filter(
    (provider) => !Object.hasOwn(gatewayProviders, provider),
  );
  if (unsupported.length > 0) {
    throw new Error(
      `AI_GATEWAY_BYOK_PROVIDERS 包含不支持的 Provider：${[
        ...new Set(unsupported),
      ].join(', ')}。当前支持 openai、deepseek、gemini`,
    );
  }
  return [...new Set(configured)];
}

export function usesCloudflareGateway(env, provider) {
  return configuredProviderNames(env).includes(provider);
}

export function cloudflareGatewayFallbackToDirect(env) {
  const configured = env.AI_GATEWAY_BYOK_FALLBACK_TO_DIRECT?.trim().toLowerCase();
  if (!configured) return true;
  return !['false', '0', 'no', 'off'].includes(configured);
}

function requiredValue(value, name) {
  const normalized = typeof value === 'string' ? value.trim() : '';
  if (!normalized) {
    throw new Error(`Cloudflare AI Gateway BYOK 未配置 ${name}`);
  }
  return normalized;
}

export function cloudflareGatewayBaseUrl(env, provider, apiVersion = '') {
  if (!usesCloudflareGateway(env, provider)) {
    throw new Error(`${provider} 未启用 Cloudflare AI Gateway BYOK`);
  }
  const config = gatewayProviders[provider];
  if (!config) {
    throw new Error(`${provider} 不支持 Cloudflare AI Gateway Provider Native 路由`);
  }
  const accountId = requiredValue(
    env.CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID,
    'CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID',
  );
  const gatewayId =
    env.CLOUDFLARE_AI_GATEWAY_ID?.trim() || 'default';
  const version =
    typeof apiVersion === 'string' && apiVersion.trim()
      ? `/${apiVersion.trim().replace(/^\/+|\/+$/g, '')}`
      : '';
  return (
    `${gatewayOrigin}/${encodeURIComponent(accountId)}/` +
    `${encodeURIComponent(gatewayId)}/${config.path}${version}`
  );
}

export function cloudflareGatewayHeaders(env) {
  const token = requiredValue(
    env.CLOUDFLARE_AI_GATEWAY_TOKEN,
    'CLOUDFLARE_AI_GATEWAY_TOKEN',
  );
  const alias = env.CLOUDFLARE_AI_GATEWAY_BYOK_ALIAS?.trim() ?? '';
  return {
    'cf-aig-authorization': `Bearer ${token}`,
    ...(alias && alias.toLowerCase() !== 'default'
      ? { 'cf-aig-byok-alias': alias }
      : {}),
  };
}

export function cloudflareGatewayJsonHeaders(env) {
  return {
    ...cloudflareGatewayHeaders(env),
    'Content-Type': 'application/json',
  };
}

export function cloudflareGatewayRoute(env, provider) {
  const config = gatewayProviders[provider];
  if (!config) {
    throw new Error(`${provider} 不支持 Cloudflare AI Gateway Provider Native 路由`);
  }
  return `Cloudflare AI Gateway · ${config.label} BYOK`;
}
