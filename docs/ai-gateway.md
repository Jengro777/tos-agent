# OpenAI / 阿里云百炼 / DeepSeek / 智谱 / Gemini 系统默认模型

Gemini 接口以 Google AI Studio 官方文档为准：

- [Gemini API 文档](https://ai.google.dev/gemini-api/docs)
- [生成内容 REST API](https://ai.google.dev/api/generate-content)
- [查询模型列表](https://ai.google.dev/api/models)
- [文件输入方式](https://ai.google.dev/gemini-api/docs/file-input-methods)

智谱接口以 BigModel 官方文档为准：

- [快速开始与鉴权](https://docs.bigmodel.cn/cn/api/introduction)
- [对话补全（图片、视频理解）](https://docs.bigmodel.cn/api-reference/%E6%A8%A1%E5%9E%8B-api/%E5%AF%B9%E8%AF%9D%E8%A1%A5%E5%85%A8)
- [图像生成](https://docs.bigmodel.cn/api-reference/%E6%A8%A1%E5%9E%8B-api/%E5%9B%BE%E5%83%8F%E7%94%9F%E6%88%90)
- [视频生成（异步）](https://docs.bigmodel.cn/api-reference/%E6%A8%A1%E5%9E%8B-api/%E8%A7%86%E9%A2%91%E7%94%9F%E6%88%90%E5%BC%82%E6%AD%A5)
- [查询异步结果](https://docs.bigmodel.cn/api-reference/%E6%A8%A1%E5%9E%8B-api/%E6%9F%A5%E8%AF%A2%E5%BC%82%E6%AD%A5%E7%BB%93%E6%9E%9C)

千问接口以阿里云百炼官方文档为准：

- [获取与配置百炼 API Key](https://help.aliyun.com/zh/model-studio/get-api-key)
- [百炼 Responses API](https://help.aliyun.com/zh/model-studio/qwen-api-via-openai-responses)
- [百炼图像生成与编辑](https://help.aliyun.com/zh/model-studio/qwen-image-generation-and-editing-api-reference)
- [百炼查询模型列表](https://help.aliyun.com/zh/model-studio/list-models)
- [百炼查询模型授权](https://help.aliyun.com/zh/model-studio/list-model-permissions)

系统默认模型由 Cloudflare Pages Function 在服务端按服务商选择路由：

```text
Flutter Web
→ POST /api/ai/chat
→ Cloudflare Pages Function
→ 官方直连，或 Cloudflare AI Gateway Provider Native + BYOK
→ OpenAI / 阿里云百炼 / DeepSeek / 智谱 / Gemini

SKU 规格图
→ POST /api/ai/image
→ Cloudflare Pages Function
→ 阿里云百炼图片模型 / OpenAI GPT Image / 智谱 GLM-Image / Gemini Image

商品视频
→ POST /api/ai/video
→ Cloudflare Pages Function
→ OpenAI Sora / 千问万相 / 智谱 CogVideoX / Gemini Veo
→ GET /api/ai/video?taskId=...
```

直连 Provider 的 API Key 保存在 Pages Secret；Cloudflare AI Gateway 路由的
Provider Key 保存在 Gateway 的 Provider Keys 中。两类凭据都不会进入 Flutter Web、
GitHub 构建参数或浏览器响应。模型页面中的默认模型显示为“系统托管”，不提供查看
密钥和移除密钥操作。

## 官方直连与 Cloudflare AI Gateway BYOK 共存

两种路由按 Provider 选择，可以在同一 Pages 部署中并存：

| Provider | 官方直连 | Cloudflare AI Gateway BYOK |
| --- | --- | --- |
| OpenAI | 支持，读取 `OPENAI_API_KEY` | 支持 |
| DeepSeek | 支持，读取 `DEEPSEEK_API_KEY` | 支持 |
| Gemini | 支持，读取 `GEMINI_API_KEY` | 支持（Google AI Studio） |
| 千问 | 支持，读取 `DASHSCOPE_API_KEY` | 暂不接入，继续直连 |
| 智谱 | 支持，读取 `ZHIPU_API_KEY` | 暂不接入，继续直连 |

`AI_GATEWAY_BYOK_PROVIDERS` 是逗号分隔的 Provider 列表。列表中的 Provider 走
Cloudflare AI Gateway，其他 Provider 无条件保留现有官方直连。例如：

```text
AI_GATEWAY_BYOK_PROVIDERS=openai,deepseek,gemini
```

上例表示 OpenAI、DeepSeek、Gemini 使用 Gateway BYOK，千问和智谱仍直连。留空或
不配置时所有 Provider 都使用官方直连，因此默认行为与旧版本一致。Gateway 路由
只发送 `cf-aig-authorization`，不发送 Provider 的 `Authorization` 或
`x-goog-api-key`；Cloudflare 会在请求缺少 Provider 鉴权头时注入已保存的 Key。

启用 Gateway 的 Provider 默认采用“Cloudflare AI Gateway 优先，官方直连兜底”：

- 正常请求先走 Gateway BYOK。
- Gateway 连接失败、超时、鉴权失败、返回非成功状态，或响应无法完成解析时，如果
  对应 Provider 的 Pages Secret 存在，立即重试官方直连。
- 请求体校验失败不会重试，避免对明显无效的模型输入重复调用。
- 直连成功后，响应的 `upstream` 为官方直连，并附带 `fallbackFrom`、
  `fallbackReason` 和 `fallbackUsed: true`，便于日志定位。
- 如果只配置了 Gateway、没有 Provider Pages Secret，则没有可用兜底，请求返回
  Gateway 的真实错误。
- 设置 `AI_GATEWAY_BYOK_FALLBACK_TO_DIRECT=false` 可以关闭自动兜底，只保留
  Gateway 主路由。

Gateway 参数缺失但直连凭据存在时，也会按上述规则尝试直连。个人 API Key 的模型目录
查询始终使用该 Key 直连，不会被服务端 BYOK 路由截获。

### Cloudflare 配置

1. 在 Cloudflare 控制台进入 **AI > AI Gateway**，创建或打开 Gateway。
2. 在 Gateway 设置中开启 **Authenticated Gateway**，创建只用于运行请求的 Token。
3. 在 **Provider Keys** 中分别添加 OpenAI、DeepSeek、Google AI Studio 的 Key。
   默认 alias 为 `default`；如果使用其他 alias，同时配置
   `CLOUDFLARE_AI_GATEWAY_BYOK_ALIAS`。
4. 把 Account ID、Gateway ID 和 Gateway Token 写入 Pages 的 Variables and Secrets。

| 名称 | 类型 | 内容 |
| --- | --- | --- |
| `AI_GATEWAY_BYOK_PROVIDERS` | Variable | 逗号分隔，当前支持 `openai`、`deepseek`、`gemini` |
| `CLOUDFLARE_AI_GATEWAY_ACCOUNT_ID` | Variable | Cloudflare Account ID |
| `CLOUDFLARE_AI_GATEWAY_ID` | Variable | Gateway ID，未配置时使用 `default` |
| `CLOUDFLARE_AI_GATEWAY_TOKEN` | Secret | 在 Authenticated Gateway 设置中生成的运行 Token |
| `CLOUDFLARE_AI_GATEWAY_BYOK_ALIAS` | Variable | 可选，非 `default` 的 Provider Key alias |
| `AI_GATEWAY_BYOK_FALLBACK_TO_DIRECT` | Variable | 可选，默认 `true`；设为 `false` 时禁用直连兜底 |

已经走 BYOK 的 Provider 可以不配置对应的 Pages Secret；如果希望启用直连兜底，则
保留该 Provider Secret。未走 BYOK 的 Provider 只读取自己的 Provider Secret。
不要把 Cloudflare Gateway Token 填入 Provider Key 字段，也不要向 BYOK 请求添加
占位 Provider Key。

## 最简配置

在 Pages 项目的生产环境 `Variables and Secrets` 中配置：

| 名称 | 类型 | 内容 |
| --- | --- | --- |
| `OPENAI_API_KEY` | Secret | OpenAI Project Secret Key |
| `DASHSCOPE_API_KEY` | Secret | 阿里云百炼 API Key，必须与地域和业务空间匹配 |
| `DEEPSEEK_API_KEY` | Secret | DeepSeek API Key |
| `ZHIPU_API_KEY` | Secret | 智谱 BigModel 标准模型 API Key |
| `GEMINI_API_KEY` | Secret | Google AI Studio / Gemini API Key |
| `AI_ALLOWED_ORIGINS` | Variable | 可选，额外允许的来源，逗号分隔 |
| `AI_IMAGE_PROVIDER` | Variable | 可选，`qwen`、`openai`、`zhipu` 或 `gemini`；未设置时按已配置 Key 选择 |
| `OPENAI_IMAGE_MODEL` | Variable | 可选，默认 `gpt-image-2` |
| `QWEN_IMAGE_MODEL` | Variable | 可选，默认 `qwen-image-3.0-pro` |
| `ZHIPU_IMAGE_MODEL` | Variable | 可选，默认 `glm-image` |
| `GEMINI_IMAGE_MODEL` | Variable | 可选，默认 `gemini-3.1-flash-image` |
| `ZHIPU_IMAGE_WATERMARK_ENABLED` | Variable | 可选，`true` 时启用智谱图片水印，默认关闭 |
| `AI_VIDEO_PROVIDER` | Variable | 可选，`openai`、`qwen`、`zhipu` 或 `gemini`；客户端未传服务商时使用，默认 `zhipu` |
| `OPENAI_VIDEO_MODEL` | Variable | 可选，默认 `sora-2` |
| `QWEN_VIDEO_T2V_MODEL` | Variable | 可选，千问文生视频默认 `wan2.6-t2v` |
| `QWEN_VIDEO_I2V_MODEL` | Variable | 可选，千问图生视频默认 `wan2.6-i2v-flash` |
| `ZHIPU_VIDEO_MODEL` | Variable | 可选，默认 `cogvideox-3` |
| `GEMINI_VIDEO_MODEL` | Variable | 可选，默认 `veo-3.1-fast-generate-preview` |
| `ZHIPU_BASE_URL` | Variable | 可选，默认 `https://open.bigmodel.cn/api/paas/v4` |
| `BAILIAN_BASE_URL` | Variable | 建议配置业务空间专属域名；未配置时使用北京地域 `https://dashscope.aliyuncs.com` |
| `GEMINI_BASE_URL` | Variable | 可选，默认 `https://generativelanguage.googleapis.com/v1beta` |

Worker 会直接调用：

```text
OpenAI 文本 → https://api.openai.com/v1/responses
百炼文本 → https://dashscope.aliyuncs.com/compatible-mode/v1/responses
百炼生图 → https://dashscope.aliyuncs.com/compatible-mode/v1/images/generations
百炼编辑 → https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation
百炼任务 → https://dashscope.aliyuncs.com/api/v1/tasks/<task_id>
DeepSeek 文本 → https://api.deepseek.com/chat/completions
OpenAI 图片 → https://api.openai.com/v1/images/generations 或 /edits
OpenAI 视频 → https://api.openai.com/v1/videos
千问视频 → https://dashscope.aliyuncs.com/api/v1/services/aigc/video-generation/video-synthesis
千问结果 → https://dashscope.aliyuncs.com/api/v1/tasks/<task_id>
智谱文本 → https://open.bigmodel.cn/api/paas/v4/chat/completions
智谱生图 → https://open.bigmodel.cn/api/paas/v4/images/generations
智谱视频 → https://open.bigmodel.cn/api/paas/v4/videos/generations
智谱结果 → https://open.bigmodel.cn/api/paas/v4/async-result/<id>
Gemini 文本 → https://generativelanguage.googleapis.com/v1beta/models/<model>:generateContent
Gemini 模型 → https://generativelanguage.googleapis.com/v1beta/models
Gemini 图片 → https://generativelanguage.googleapis.com/v1beta/models/<model>:generateContent
Gemini 视频 → https://generativelanguage.googleapis.com/v1beta/models/<model>:predictLongRunning
Gemini 结果 → https://generativelanguage.googleapis.com/v1beta/<operation-name>
```

未启用 BYOK 的服务商继续直接使用 Pages Secret 调用官方 API。启用 BYOK 的 OpenAI、
DeepSeek 和 Gemini 请求改走 Cloudflare Provider Native Gateway；千问和智谱保持
官方直连。百炼图片生成使用 OpenAI 兼容协议；需要参考图的图像编辑、异步任务和任务
查询使用 DashScope 原生协议。项目直接通过 `fetch` 调用 HTTP API，因此不需要在
浏览器或 Flutter 中安装 Python、Java 或 Node.js SDK。

生产环境建议把 `BAILIAN_BASE_URL` 配置为控制台对应地域的业务空间专属域名，例如：

```text
https://<WorkspaceId>.cn-beijing.maas.aliyuncs.com
```

API Key、模型、地域和 Base URL 必须属于同一地域与业务空间。

Web 端默认请求同域 `/api/ai/chat`。桌面客户端默认请求：

```text
https://tos-agent.pages.dev/api/ai/chat
```

使用自定义域名时，可以通过 GitHub Actions Repository Variable
`AI_CHAT_ENDPOINT` 覆盖。

每个直连服务商只读取自己的 Pages Secret。BYOK 路由只读取 Cloudflare Gateway
Token，不读取对应 Provider Secret。项目仍不支持 Cloudflare 账户级余额查询；
DeepSeek 通过 BYOK 路由时，模型页会提示到 DeepSeek 控制台查看余额。

## 动态模型目录

前端不内置具体模型 ID。模型页和发布页通过以下接口获取当前密钥实际可访问的模型：

```http
GET /api/ai/models
Authorization: Bearer <当前店铺 Access Token>
```

直连时，服务端使用 Pages Secret 调用 OpenAI `/v1/models` 或 DeepSeek `/models`；
BYOK 时，服务端使用同一 Gateway 路由调用 Provider Native `/models`，只发送
Cloudflare Gateway Token。两种方式都会过滤不适用于商品文本生成的模型。
智谱没有公开的模型列表接口，因此目录使用 BigModel 官方文档中兼容 Chat Completions
的模型 ID，并在响应中明确标注来源；模型是否对当前 Key 开放仍以实际调用为准。

千问模型目录需要先查询当前业务空间已授权的推理模型：

```text
GET /api/v1/models/permissions
authorization_scope=AUTHORIZED
action=INFERENCE
page_no=<页码>
page_size=200
```

然后查询百炼官方模型目录：

```text
GET /api/v1/models
providers=qwen
capabilities=TG
language=zh-CN
page_no=<页码>
page_size=100
```

Worker 会在授权查询成功时，将模型目录与 `permissions[].model` 中
`permissions.inference=true` 的集合取交集，再读取 `output.models[]`，映射
`model`、`name`、`provider`、
`inference_metadata`、`model_info`、`published_time` 等字段，并在 `total` 未读完时
继续分页。授权查询暂不可用但模型列表接口正常时，仍返回模型列表并在目录信息中附带
授权查询错误；模型列表接口失败时，千问目录显示为不可用。

“添加模型”弹窗在输入个人 API Key 后，会通过同一个鉴权接口调用所选供应商的模型目录：
OpenAI 使用 `/v1/models`，DeepSeek 使用 `/models`，千问使用百炼 `/api/v1/models`。
智谱使用服务端内置的官方文档目录，因为平台没有提供公开的模型列表 HTTP 接口。
返回的模型 ID 会回填到“模型名称”下拉框，个人 Key 只在本次服务端查询中作为上游鉴权
使用，不写入目录响应。
返回内容包含真实模型 ID、显示名、上下文窗口、输出上限及输入/输出模态。
新增、下线或改名模型后，客户端刷新模型目录即可同步。

目录会过滤嵌入、审核、语音、实时、搜索、图片生成、视频生成等专用接口模型，
避免将不能直接用于商品信息生成的模型混入选择器。目录只保留当前可用的最新稳定
主版本，例如存在 GPT-5.x 时不再返回 GPT-4.x 和 o3 等旧代模型；无版本号的服务商
别名仍会保留。每个服务商还会返回最多 5 个
`recommendedModels`，按稳定版优先、模型版本、Pro/Max 等档位、发布时间排序。
发布页默认只展示这些最新通用模型；已选中的其他模型会保留，用户仍可通过
“查看全部”切换到目录中的其他通用模型。模型设置页也按推荐顺序排列下拉选项。

Gemini 使用 `GET /v1beta/models?pageSize=1000` 查询当前 Key 可访问的模型，并按
`nextPageToken` 自动翻页。目录只保留 `supportedGenerationMethods` 含
`generateContent` 的模型，资源名 `models/gemini-*` 会转换为客户端可直接使用的
`gemini-*` ID。

## API 请求

```http
POST /api/ai/chat
Authorization: Bearer <当前店铺 Access Token>
Content-Type: application/json
```

```json
{
  "provider": "openai",
  "model": "gpt-5.1",
  "maxOutputTokens": 1200,
  "payload": {
    "instructions": "system prompt",
    "input": "user prompt",
    "text": {
      "format": {
        "type": "json_schema",
        "name": "product_response",
        "strict": true,
        "schema": {}
      }
    }
  }
}
```

Worker 会：

- 拒绝非白名单 Provider、模型和来源。
- 只转发允许的请求字段。
- 限制请求体、Prompt 和输出 Token 大小。
- 使用 Pages Secret 直接调用对应服务商，不接受客户端回传的系统 Key。
- 文本请求超时时间为 110 秒，并返回可诊断的 `requestId`。

百炼请求示例：

```json
{
  "provider": "qwen",
  "model": "qwen3.8-max",
  "maxOutputTokens": 12000,
  "payload": {
    "instructions": "system prompt",
    "input": "user prompt",
    "reasoning": { "effort": "medium" },
    "text": {
      "format": {
        "type": "json_schema",
        "name": "product_response",
        "strict": true,
        "schema": {}
      }
    }
  }
}
```

百炼还支持安全白名单内的 `previous_response_id`、`store`、`temperature` 和
`top_p`。返回结构为 Responses API 的 `output[].content[].output_text`，商品生成和
独立英文审核都复用现有解析逻辑。

智谱请求示例：

```json
{
  "provider": "zhipu",
  "model": "glm-5.3-flash",
  "maxOutputTokens": 12000,
  "payload": {
    "messages": [
      {
        "role": "user",
        "content": [
          {
            "type": "image_url",
            "image_url": { "url": "https://example.com/product.jpg" }
          },
          {
            "type": "video_url",
            "video_url": { "url": "https://example.com/product.mp4" }
          },
          { "type": "text", "text": "Describe this product." }
        ]
      }
    ],
    "response_format": { "type": "json_object" }
  }
}
```

智谱图片最多 20 张，视频最多 4 个。图片可为 HTTPS 或 PNG、JPEG、WebP Data URL；
视频必须为 HTTPS URL。返回结构为 Chat Completions 的
`choices[].message.content`。

商品视频区域提供“AI 理解视频”入口。当前只允许默认模型为智谱视觉模型时调用；
本地视频文件名不是可访问 URL，必须先生成视频或填写 HTTPS 视频链接。

商品生成请求使用 `maxOutputTokens: 12000`；Worker 接受 64–16000 的输出上限。
视觉模型的文本 Prompt 合计最多 1000000 字符，DeepSeek 文本编辑最多 200000 字符；
请求体最多 12 MiB（同时检查实际读取字节数）。客户端遇到超长 HTML 素材时会先移除
脚本、样式、标签和重复页面结构；仍超过安全长度时保留首尾内容，避免页面代码导致
文本素材超过模型输入上限。

Gemini 请求示例：

```json
{
  "provider": "gemini",
  "model": "gemini-3.8-flash",
  "maxOutputTokens": 12000,
  "payload": {
    "system_instruction": {
      "parts": [{ "text": "system prompt" }]
    },
    "contents": [{
      "role": "user",
      "parts": [
        { "text": "Generate an English product listing." },
        {
          "inline_data": {
            "mime_type": "image/png",
            "data": "<base64>"
          }
        }
      ]
    }],
    "generation_config": {
      "response_mime_type": "application/json",
      "response_json_schema": {}
    }
  }
}
```

Gemini 图片既可直接传 PNG、JPEG、WebP、HEIC、HEIF Base64，也可通过公开 HTTPS
地址使用 `file_data.file_uri`。视频理解使用同样结构并提供 `video/mp4`、
`video/webm`、`video/quicktime` 或 `video/x-matroska`。Worker 会校验媒体数量、
MIME、Base64、HTTPS 和 Schema，再转发到 Gemini `generateContent`。Gemini 图片生成
通过 `generationConfig.responseModalities: ["TEXT", "IMAGE"]` 读取返回的
`inlineData`。Gemini 视频生成调用 Veo `predictLongRunning`，完成后携带
`x-goog-api-key` 下载视频。

OpenAI `payload.input` 还支持带图片的消息数组：

```json
[
  {
    "role": "user",
    "content": [
      { "type": "input_text", "text": "根据这些商品素材生成信息" },
      {
        "type": "input_image",
        "image_url": "https://example.com/product.jpg",
        "detail": "auto"
      }
    ]
  }
]
```

图片地址可以是 HTTPS URL，或 PNG、JPEG、WebP、GIF 的 Base64 Data URL；
不能提交浏览器本地的 `blob:` URL。请求保留最多 30 条消息。图片容量按模型处理：
OpenAI 最多 1500 张，千问 Base64 输入最多 250 张，Gemini 最多 3600 张，
智谱最多 20 张。网关会对超出容量的媒体做防御性截断，不再返回图片数量错误；
客户端会在发送前均匀选取代表图，未选中的素材不会阻断商品生成。
DeepSeek 只接受文本消息，不会丢弃图片后继续生成。

## 局部 AI 优化

右侧“AI 优化助手”复用 `POST /api/ai/chat`。客户端发送当前表单快照、产品素材、
用户请求、编辑范围以及 `allowed_changes` 字段清单，并使用
`optimization_assistant_response` 严格 JSON Schema 获取
`summary`、`changes` 和 `warnings`。

客户端按编辑范围校验每个 `changes[].field`，只把允许字段回填到当前表单：

- 商品分类只允许 `category`，且必须匹配平台分类目录中的真实路径；
- 产品名称与标题只允许 `product_name`、`title`；
- 编码、关键词、五点描述和规格名称分别使用对应的固定字段键；
- 越界字段、空内容和非英文客户文案不会回填，并会在助手中显示提示；
- 图片与视频的实际生成仍走独立图片/视频接口，不会由文本优化请求伪造。

请求使用当前默认模型和当前店铺 Bearer Token，并遵循“AI 优化助手系统 Prompt”。
如果供应商拒绝、返回非法 JSON 或网络失败，助手直接显示真实错误，不再返回模拟成功。

## 百炼输入项

仅当创建 Responses 时设置了 `store: true`，才能查询该 Response 的输入项：

```http
GET /api/ai/input-items?responseId=resp_xxx&limit=20&order=desc&after=msg_xxx
Authorization: Bearer <当前店铺 Access Token>
```

Worker 代理阿里云百炼
`GET /compatible-mode/v1/responses/{response_id}/input_items`，校验 `limit`
（1–100）、排序方向、翻页 `after` 和 Response ID，不把 API Key 返回客户端。

## 防滥用

拥有网页访问权限的用户仍然可以消耗系统默认模型额度，因此必须为 `/api/ai/chat`
配置 Rate Limiting，并在各 Provider 账户设置预算。当前
Function 会校验请求携带 Bearer Token、模型白名单和输出上限，但这些不能替代服务端
会话真实性校验。正式开放额度前，应让 Worker 调用商家后台的 Token 校验或
Introspection 接口。

## 英文输出检查

商品生成包含独立的语言审核请求。文案先检查所有递归字段及动态属性键是否含非拉丁文字，
再通过独立的英文语义审核识别法语、西班牙语等仅含拉丁字母的非英文文案。英文检查
只生成人工确认提示，不会触发重新生成，也不会阻断结果回填。SKU、平台 ID 与真实图片
URL 属于标识，不做文案翻译。平台中文类目/品牌保留在内部映射，不放入英文展示文案。

图片在生成前通过实际图片输入审核，可返回整图无文字或仅英文的图片。原品牌、标签、
水印也无例外；图片无法读取、文字模糊或审核失败时排除。商品信息生成不接受
DeepSeek；OpenAI、千问、智谱和 Gemini 分别使用各自的图片内容格式。上传图片和素材文字中的
图片链接都会进入最终商品识别请求，生成 JSON、表单和自动上传原图只使用审核通过的
集合，不能仅凭模型写出的 alt text 声称图片已翻译。

商品返回后会执行独立的源商品一致性审核：审核模型同时查看真实图片和源文字，检查
生成商品结构、材质、用途、变体及所选类目是否一致。不一致时会把具体问题交给生成
模型纠正一次；第二次仍不一致时只清除审核指定的问题字段，类目错误会清除
`category` 与 `category_id`，其余可确认字段继续回填并显示人工确认提示。审核服务
无法完成时同样不回填类目，但不会丢弃整份商品结果。该审核不把类目路径当作商品事实，
也要求类目必须具体匹配源商品。

这会增加模型请求数量及等待时间。视觉审核属于模型判断，无法提供像素级零漏检保证；
也不执行原图擦字或英文重绘。

## 模型余额

模型页通过 `GET /api/ai/balance` 查询系统托管模型的余额，接口同样要求当前店铺
Bearer Token：

```http
GET /api/ai/balance
Authorization: Bearer <当前店铺 Access Token>
```

- OpenAI 本身不提供可用的剩余额度查询 API，因此 OpenAI 卡片显示不可用原因，
  需要在 OpenAI 控制台查看用量和额度。
- DeepSeek 使用官方 `GET https://api.deepseek.com/user/balance`，读取
  `balance_infos` 中的币种和可用余额。
- 查询凭据只保存在 Pages Secret，不会返回客户端。缺少查询凭据或供应商暂不可用时，
  卡片显示不可用原因，不影响模型测试和调用。

阿里云百炼当前没有在本项目使用的文档中提供账户余额查询接口，因此千问模型卡片
会显示“暂不可用”，这不表示模型不可调用。

## SKU 规格图

商品分类匹配完成后，Flutter 客户端会调用商家后台分类规格模板接口：

```text
GET /product/mmsGoodsSpecModel/seller/listGoodsSpecModelByCategoryId?categoryId=<分类 ID>
```

当第一组规格的 `isPictureUpload=1` 时，每个规格值必须上传图片，保存草稿和发布按钮
都会阻止缺失数据。SKU 表支持逐项上传，也支持调用 `/api/ai/image` 生成。

AI 生成会优先把已审核商品图作为图片编辑参考，提示词只改变当前规格属性，
保持商品身份、结构和比例不变。生成结果先上传到商家后台
`product-pic-bucket/product_pic`，再写入：

- `specs[0].specValues[].picture`
- `skus[].picture`
- `skus[].goodsSkuSaleAttrValue[0].picture`

图片生成接口使用当前店铺 Bearer Token 做基础身份门禁，Provider Key 只保存在 Pages
Secret。正式开放额度前仍需为 `/api/ai/image` 单独配置 Rate Limiting 和预算；当前
Bearer Token 校验不能替代商家会话真实性校验。

`POST /api/ai/image` 可接收可选的 `"provider": "qwen"`、`"openai"`、
`"zhipu"` 或 `"gemini"`。未指定时由 `AI_IMAGE_PROVIDER` 决定；未显式配置时按已配置的
`DASHSCOPE_API_KEY`、`ZHIPU_API_KEY`、`GEMINI_API_KEY`、`OPENAI_API_KEY` 顺序选择。
千问 3.0 系列（百炼平台）请求 `response_format: b64_json`，图像编辑时接收 Data URL；其他系列
使用 URL 后由 Worker 下载。两种结果都会统一转换为客户端现有的 `image.base64` 和
`image.mimeType`。

异步文生图入口：

```http
POST /api/ai/image-task
GET  /api/ai/image-task?taskId=<task_id>
Authorization: Bearer <当前店铺 Access Token>
```

POST 提交 `prompt`、可选 `model`、`size`（默认 `1024*1024`）和 `n`（1–6），返回
`taskId` 与 `PENDING/RUNNING/SUCCEEDED/FAILED/CANCELED/UNKNOWN` 状态。查询成功时
同时返回临时图片地址列表和已下载并编码的 `image.base64`，避免浏览器跨域下载失败。

智谱图片生成使用 `"provider": "zhipu"`，当前公开接口是文生图，不支持把
`referenceImageUrl` 当作编辑参考图；传入参考图会明确返回 400，而不是静默忽略。
结果 URL 的有效期为 30 天，Worker 会立即下载并转换为 `image.base64` 供商家后台上传。

## 商品视频生成

商品生成不会自动生成视频。单独选择“商品视频”AI 编辑范围且商品必填项全部完成后，
“AI 生成视频”按钮才可用。客户端根据当前默认模型所在服务商选择视频接口，服务端接口为：

```http
POST /api/ai/video
GET  /api/ai/video?taskId=<task_id>
Authorization: Bearer <当前店铺 Access Token>
```

提交字段：

```json
{
  "prompt": "Slow camera orbit around the product.",
  "provider": "openai",
  "model": "sora-2",
  "imageUrls": ["https://example.com/first.jpg"],
  "size": "1280x720",
  "duration": 8
}
```

`provider` 支持 `openai`、`qwen`、`zhipu`、`gemini`；未传时使用 `AI_VIDEO_PROVIDER`。
`imageUrls` 可为空或单张首帧。智谱额外支持两张首尾帧。视频提示词最多 512 个字符。
Worker 会把各服务商的 `queued`、`in_progress`、`PROCESSING`、`SUCCESS`、`FAILED`
等状态统一为 `PENDING`、`RUNNING`、`SUCCEEDED`、`FAILED`、`CANCELED`。
客户端每 5 秒查询一次，最长等待 10 分钟。

- OpenAI 使用 `/v1/videos`，完成后通过 `/v1/videos/<id>/content` 下载视频。
- 千问根据是否带参考图选择文生视频或图生视频模型。
- 智谱使用 CogVideoX，并通过异步结果读取视频。
- Gemini 使用 Veo `predictLongRunning` 操作，查询完成后从生成的视频 URI 下载。
- 四家完成后均优先把视频上传到商家素材存储并回填链接；下载或上传失败时保留其临时 URL 作为回退。

官方接口参考：

- [OpenAI Video generation](https://developers.openai.com/api/docs/guides/video-generation)
- [千问万相文生视频](https://help.aliyun.com/zh/model-studio/legacy-wan-text-to-video-api-reference)
- [千问万相图生视频](https://help.aliyun.com/zh/model-studio/legacy-image-to-video-api-reference)
- [智谱视频生成](https://docs.bigmodel.cn/api-reference/%E6%A8%A1%E5%9E%8B-api/%E8%A7%86%E9%A2%91%E7%94%9F%E6%88%90%E5%BC%82%E6%AD%A5)
- [Gemini Veo 视频生成](https://ai.google.dev/gemini-api/docs/veo)
