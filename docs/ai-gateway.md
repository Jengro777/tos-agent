# OpenAI / DeepSeek 系统默认模型

系统默认模型由 Cloudflare Pages Function 在服务端调用 Provider：

```text
Flutter Web
→ POST /api/ai/chat
→ Cloudflare Pages Function
→ OpenAI / DeepSeek

SKU 规格图
→ POST /api/ai/image
→ Cloudflare Pages Function
→ OpenAI GPT Image
```

Provider API Key 只保存在 Pages Secret，不会进入 Flutter Web、GitHub 构建参数或
浏览器响应。模型页面中的默认模型显示为“系统托管”，不提供查看密钥和移除密钥操作。

## 最简配置

在 Pages 项目的生产环境 `Variables and Secrets` 中配置：

| 名称 | 类型 | 内容 |
| --- | --- | --- |
| `OPENAI_API_KEY` | Secret | OpenAI Project Secret Key |
| `DEEPSEEK_API_KEY` | Secret | DeepSeek API Key |
| `AI_ALLOWED_ORIGINS` | Variable | 可选，额外允许的来源，逗号分隔 |
| `OPENAI_IMAGE_MODEL` | Variable | 可选，默认 `gpt-image-2` |

Worker 会直接调用：

```text
OpenAI   → https://gateway.ai.cloudflare.com/v1/<account>/<gateway>/openai/responses
DeepSeek → https://gateway.ai.cloudflare.com/v1/<account>/<gateway>/deepseek/chat/completions
OpenAI Images → https://gateway.ai.cloudflare.com/v1/<account>/<gateway>/openai/images/generations 或 /edits
```

Web 端默认请求同域 `/api/ai/chat`。桌面客户端默认请求：

```text
https://tos-agent.pages.dev/api/ai/chat
```

使用自定义域名时，可以通过 GitHub Actions Repository Variable
`AI_CHAT_ENDPOINT` 覆盖。

如果完整配置了 AI Gateway，Worker 会优先通过 AI Gateway BYOK 调用。未完整配置
AI Gateway 时，才回退到 Pages Secret 直连对应 Provider。

可选的 AI Gateway 环境变量：

```text
CF_AIG_ACCOUNT_ID
CF_AIG_GATEWAY_ID
CF_AIG_AUTHORIZATION
CF_AIG_BYOK_ALIAS
CF_BILLING_API_TOKEN
```

`CF_BILLING_API_TOKEN` 仅用于查询 Cloudflare AI Gateway 信用余额；未单独配置时会复用
`CF_AIG_AUTHORIZATION`。Token 需要具备 AI Gateway Read 权限。

## 动态模型目录

前端不内置具体模型 ID。模型页和发布页通过以下接口获取当前密钥实际可访问的模型：

```http
GET /api/ai/models
Authorization: Bearer <当前店铺 Access Token>
```

Worker 优先通过 AI Gateway BYOK 调用 `openai/models` 和 `deepseek/models`，Gateway
不可用时再使用 Pages Secret 调用 OpenAI `/v1/models` 或 DeepSeek `/models`。
返回内容包含真实模型 ID、显示名、上下文窗口、输出上限及输入/输出模态。
新增、下线或改名模型后，客户端刷新模型目录即可同步。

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
- 优先通过 AI Gateway BYOK 调用，避免在 Worker 请求中携带 Provider Key。
- 只有 AI Gateway 未完整配置时，才回退到 Pages Secret 直连 Provider。
- 超时时间为 60 秒，并返回可诊断的 `requestId`。

商品生成请求使用 `maxOutputTokens: 12000`；Worker 接受 64–16000 的输出上限。
文本 Prompt 合计最多 200000 字符，请求体最多 12 MiB（同时检查实际读取字节数）。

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
不能提交浏览器本地的 `blob:` URL。最多 20 张图片、30 条消息；
DeepSeek 仍只接受文本消息，不会丢弃图片后继续生成。

## 防滥用

拥有网页访问权限的用户仍然可以消耗系统默认模型额度，因此必须同时在 Cloudflare 为
`/api/ai/chat` 配置 Rate Limiting，并在 AI Gateway 或 Provider 账户设置预算。当前
Function 会校验请求携带 Bearer Token、模型白名单和输出上限，但这些不能替代服务端
会话真实性校验。正式开放额度前，应让 Worker 调用商家后台的 Token 校验或
Introspection 接口。

## 英文输出检查

商品生成包含独立的语言审核请求。文案先检查所有递归字段及动态属性键是否含非拉丁文字，
再通过独立的英文语义审核识别法语、西班牙语等仅含拉丁字母的非英文文案。失败会重新
生成一次；第二次仍不合格或无法完成审核则不返回生成结果。SKU、平台 ID 与真实图片
URL 属于标识，不做文案翻译。平台中文类目/品牌保留在内部映射，不放入英文展示文案。

OpenAI 图片在生成前通过实际 `input_image` 审核，可返回整图无文字或仅英文的图片。
原品牌、标签、水印也无例外；图片无法读取、文字模糊或审核失败时排除。DeepSeek 的
当前接入没有视觉审核，因此只返回英文文案与空图片列表。生成 JSON、表单和自动上传
原图都使用审核通过的集合，不能仅凭模型写出的 alt text 声称图片已翻译。

这会增加模型请求数量及等待时间。视觉审核属于模型判断，无法提供像素级零漏检保证；
也不执行原图擦字或英文重绘。

## 模型余额

模型页通过 `GET /api/ai/balance` 查询系统托管模型的余额，接口同样要求当前店铺
Bearer Token：

```http
GET /api/ai/balance
Authorization: Bearer <当前店铺 Access Token>
```

- OpenAI 系统模型显示 Cloudflare AI Gateway 的美元信用余额。OpenAI 本身不提供
  可用的剩余额度查询 API，因此余额来源会明确标注为 `Cloudflare AI Gateway`。
- DeepSeek 使用官方 `GET https://api.deepseek.com/user/balance`，读取
  `balance_infos` 中的币种和可用余额。
- 查询凭据只保存在 Pages Secret，不会返回客户端。缺少查询凭据或供应商暂不可用时，
  卡片显示不可用原因，不影响模型测试和调用。

## SKU 规格图

商品分类匹配完成后，Flutter 客户端会调用商家后台分类规格模板接口：

```text
GET /product/mmsGoodsSpecModel/seller/listGoodsSpecModelByCategoryId?categoryId=<分类 ID>
```

当第一组规格的 `isPictureUpload=1` 时，每个规格值必须上传图片，保存草稿和发布按钮
都会阻止缺失数据。SKU 表支持逐项上传，也支持调用 `/api/ai/image` 生成。

AI 生成会优先把已审核商品图作为 OpenAI 图片编辑参考，提示词只改变当前规格属性，
保持商品身份、结构和比例不变。生成结果先上传到商家后台
`product-pic-bucket/product_pic`，再写入：

- `specs[0].specValues[].picture`
- `skus[].picture`
- `skus[].goodsSkuSaleAttrValue[0].picture`

图片生成接口使用当前店铺 Bearer Token 做基础身份门禁，Provider Key 只保存在 Pages
Secret。正式开放额度前仍需为 `/api/ai/image` 单独配置 Rate Limiting 和预算；当前
Bearer Token 校验不能替代商家会话真实性校验。
