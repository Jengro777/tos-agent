# Tospino Agent

基于原始 PRD HTML 复刻的 Flutter 商品发布工作台，支持 Linux、macOS、Windows 桌面和 Web。

## 已实现

- 左右双栏 AI 商品发布布局，支持桌面与窄屏响应式展示
- 中文 / English 界面切换，登录页、工作台、发布表单、模型管理和弹窗同步生效
- 右侧 AI 编辑范围选择与真实模型对话，按范围生成修改并回填当前商品字段
- 图片、文本、CSV 素材选择与图片预览；Excel 需另存为 CSV
- 多店铺登录、切换和退出，发布操作仅使用当前选中店铺
- 底部工作区菜单默认进入店铺切换，并提供独立的 Prompt 管理页面
- 真实 AI 商品生成：提交素材、系统与用户 Prompt，解析 JSON 后回填表单和结果摘要
- 多服务商 AI 能力：OpenAI Sora、千问万相、智谱 CogVideoX 与 Gemini Veo 视频生成；智谱 GLM 和 Gemini 图片/视频理解
- Gemini 原生文本、结构化 JSON、图片生成与 Veo 视频任务，支持系统凭据与个人 API Key
- 商品分类、名称、品牌、编码、属性、关键词和五点描述
- 单规格/双规格 SKU 生成、价格区间与库存自动汇总
- 按平台分类读取规格模板，自动识别规格图片是否必填
- SKU 规格图手工上传和 AI 生成，发布时同步到规格值、SKU 与销售属性
- 视频、轮播图、详情图上传及 URL 添加
- 单位换算、重量尺寸与体积自动计算
- 国内/跨境运输、付款方式、售后和特殊商品合规
- 关联编码、来源表格、采购阶梯价动态增删
- Prompt 编辑弹窗、草稿和发布操作提示

## 桌面运行

`just run` 会自动识别当前系统，并启动对应的 Flutter 桌面设备：

```bash
just run
```

也可以显式指定平台：

```bash
just linux
just macos
just windows
```

### Linux

Debian/Ubuntu/Deepin 首次运行前安装编译依赖：

```bash
just linux-deps
```

该命令会通过 `sudo` 安装 `clang`、`cmake`、`ninja-build`、`pkg-config`、`libgtk-3-dev` 和 `liblzma-dev`。

### macOS

需要安装 Xcode、Xcode Command Line Tools 和 CocoaPods，然后运行：

```bash
flutter doctor
just macos
```

### Windows

需要安装 Visual Studio 2022，并勾选“使用 C++ 的桌面开发”工作负载，然后运行：

```bash
flutter doctor
just windows
```

## Web 运行

无需安装 Chrome，使用 Flutter Web 服务启动。开发服务启用 WASM，
并在不支持所需 WebAssembly 能力的浏览器中自动回退到 JavaScript：

```bash
just web
```

根据终端提示在浏览器打开地址即可。

## 测试与构建

```bash
just check
just build
just build-linux
just build-macos
just build-windows
just build-web
```

- Linux 构建结果：`build/linux/x64/release/bundle`
- macOS 构建结果：`build/macos/Build/Products/Release/ai_product_publisher.app`
- Windows 构建结果：`build/windows/x64/runner/Release`
- Web 构建结果：`build/web`，包含 WASM、JavaScript fallback、内容哈希资源和
  Cloudflare `_headers`

本地 `just ci` 和 GitHub Actions 会执行 `flutter analyze --fatal-infos` 质量门槛。
`just build-web` 会自动检查 WASM 入口、JavaScript fallback、
`precache_manifest.json` 和 Cloudflare 响应头。安装 Chrome 后可以单独运行浏览器
WASM 浏览器兼容测试：

```bash
just test-web
```

## 持续集成

所有推送到 `main` 的提交和 Pull Request 都会由
`.github/workflows/ci.yml` 执行格式化、严格静态分析、完整测试、浏览器素材导入测试
和 WASM 生产构建。Release 工作流监听 `main` 的推送：只要推送修改了
`pubspec.yaml`，且版本号相对推送前的 `main` 发生变化，就会打包 Windows、Linux 和
Web 并部署。macOS 构建成本较高，默认不进入主发布流程，也不会阻塞其他产物。

## GitHub Release 自动打包

在任意分支修改 `pubspec.yaml` 的 `version`，提交 PR 并合并到 `main`，或者直接将
版本提交推送到 `main`，都会触发桌面端测试、创建对应标签、Windows/Linux/Web
并行打包，并创建 GitHub Release。PR 分支上的示例：

```bash
git add pubspec.yaml
git commit -m "版本号 <version>"
git push origin <feature-branch>
```

也可以直接推送 `main`：

```bash
git switch main
git pull --ff-only
git add pubspec.yaml
git commit -m "版本号 <version>"
git push origin main
```

只有 `version` 相对于推送前的 `main` 确实发生变化，才会执行测试、创建
`v<version>` 标签并打包；仅修改其他代码、只调整 `pubspec.yaml` 的依赖但不改变
版本号，或手动推送标签都不会触发部署。

主发布默认包含以下产物：

- Windows x64 安装器：`tospino-agent-v<version>-windows-amd64-setup.exe`
- Debian/Deepin x64 安装包：`tospino-agent_<version>_amd64.deb`
- Web / Cloudflare Pages：`tospino-agent-web-v<version>.zip`

`pubspec.yaml` 是唯一需要手工修改的版本源。本地 `just` 命令和 CI 会自动读取版本，
并传给 Flutter、Windows 安装器和所有产物名称。

Web 压缩包解压后的文件就是 `build/web` 的内容，可以直接交给 Cloudflare Pages
或 Wrangler 上传。Web Release 构建固定使用正式商家环境，并将应用版本写入页面版本号。
Cloudflare 不自行监听分支构建；GitHub Actions 在版本变化后使用固定 Flutter
`3.50.0` 生成 `build/web`。Web 构建成功后会立即部署 Pages，并与 Windows、Linux
打包并行执行；Pages 和全部主发布包都成功后创建 GitHub Release。

### 手动构建并发布 macOS

需要 macOS 安装包时，在 GitHub Actions 中手动运行 `Build macOS release`
工作流。留空 `tag` 时使用当前分支 `pubspec.yaml` 的版本生成 `v<version>` 标签；
也可以填入已经存在的 Release 标签，例如 `v0.1.20`。工作流会从该标签对应的提交
并行构建 Intel 和 Apple Silicon 包，成功后自动上传并覆盖同名附件到对应
GitHub Release；Release 尚不存在时会自动创建。

手动 macOS 工作流与主发布流程彼此独立，macOS 构建失败不会阻塞 Windows、Linux、
Web、Cloudflare Pages 或主 GitHub Release。由于客户端下载接口只提供四个桌面包
全部就绪的版本，新版本需要等两个 macOS 包也上传后才会成为最新的客户端下载版本。
已安装该工作流的仓库也可以使用 GitHub CLI 触发：

```bash
gh workflow run macos-release.yml
gh workflow run macos-release.yml -f tag=v0.1.20
```

手动工作流会在 Release 中补充以下产物：

- macOS Intel：`tospino-agent-v<version>-macos-amd64.zip`
- macOS Apple Silicon：`tospino-agent-v<version>-macos-arm64.zip`

macOS 包使用 ad-hoc 签名，未使用 Apple Developer 证书进行签名和公证；公开发布时
如需避免 Gatekeeper 提示，应后续配置正式签名与 notarization secrets。

## 客户端下载

登录页和登录后的工作台都提供 Windows、macOS 和 Linux 客户端下载入口。由于 GitHub
仓库是私有的，下载地址通过 Cloudflare Pages Function 代理私有 Release，只向用户返回
四个桌面安装包都已经上传的完整版本。新版本打包未完成时继续提供上一个完整版本。

客户端启动后会主动检查最新完整版本。桌面端发现更新时，应用会按当前操作系统及
macOS CPU 架构提示用户下载对应安装包；Web 端会提示刷新当前页面以加载最新版本。
网络不可用或没有新版本时静默跳过检查。

## 国际化文案

界面文案统一使用短英文 key，并把中文作为缺失翻译时的兜底：

```dart
context.tr('workspace.brand', 'tospino智能工作台')
```

中文模式始终显示第二个参数；英文模式按第一个参数查找英文翻译，key 缺失或拼写
错误时仍显示中文兜底，便于定位具体页面。不要把中文页面文案直接作为 key。

Cloudflare 的严格发布规则、`GITHUB_TOKEN` 配置、部署方式和
`CLIENT_DOWNLOAD_ENDPOINT` 构建变量说明见
[`docs/client-downloads.md`](docs/client-downloads.md)。

系统托管的 OpenAI、DeepSeek 和 Gemini 可按服务商选择官方直连，或通过
Cloudflare AI Gateway 的 Provider Keys（BYOK）调用；千问继续直连阿里云百炼，
智谱继续直连 BigModel。Gateway 路由默认优先，并在异常时使用仍配置的直连密钥兜底；
两种路由可以在同一部署中并存，Provider Key 不进入客户端。
模型列表从供应商模型 API 动态读取，不在客户端写死；配置说明见
[`docs/ai-gateway.md`](docs/ai-gateway.md)。

## 店铺登录环境

应用没有店铺会话时只显示全局店铺登录页，不会渲染工作台导航或商品内容。登录
成功后才进入工作台；退出最后一个店铺后会立即返回全局登录页。登录和添加店铺均
支持账号密码、邮箱验证码和手机验证码三种方式。手机区号提供 252+ 国家/地区数据，
支持按中文名、英文名、ISO 代码和区号搜索。

进入工作台后，点击左侧底部的店铺卡片可以继续添加、切换或退出店铺。账号 Token
按店铺分别保存在当前应用会话中，切换店铺后发布操作只使用当前店铺；Access
Token 临近过期时会在发布前自动刷新。

店铺卡片会打开工作区菜单，第一项为“店铺切换”。菜单中的“系统 Prompt”页面用于
维护当前会话的两套独立系统配置：“发布商品”和“AI 优化助手”。发布商品 Prompt
负责商品视觉分析、SKU 安全、图片 brief 和核心上架规则；完整 JSON 结构由响应
Schema 管理，避免在 Prompt 中重复描述字段。AI 优化助手 Prompt 负责限定字段修改
边界。商品发布页里的 Prompt 弹窗是用户级补充，默认包含标准商品上架文案并支持
恢复默认，三者互不覆盖。

系统 Prompt 页面的“Response JSON”视图展示两套响应 JSON Schema。模型请求构造器
会强制锁定 JSON 输出：OpenAI Responses API 使用 `text.format.type=json_schema`，
千问 Responses 和 Gemini 使用各自原生结构化解码字段，不再重复发送文本版 Schema。
智谱和 DeepSeek Chat Completions 使用 `response_format.type=json_object`，因此仅在
这两条不支持原生 Schema 的链路上附带文本 Schema 约束。

Debug/Profile 构建默认连接测试环境：

```text
https://tospinomallapi-test.tospinomall.com
```

Release 构建默认连接正式环境。需要显式覆盖时，可以使用：

```bash
flutter run --dart-define=TOSPINO_SELLER_ENV=test
flutter build web --wasm --web-content-hash --no-deprecated-js-interop \
  --dart-define=TOSPINO_SELLER_ENV=release
```

## 商家后台接口

商品业务已接入商家后台真实接口，并使用当前选中店铺的 Access Token：

- 商品发布/保存草稿：`POST /product/goods/seller/add`
- 草稿列表：`GET /product/goods/seller/draft/query`
- 草稿更新：`PUT /product/goods/seller/draftsUpdateGoodsInfoById`
- 待审核列表：`GET /product/goods/seller/check/query`
- 分类树、可用品牌、类目服务承诺、类目属性和分类规格模板从对应商户接口动态读取
- 商品分类弹窗支持层级浏览和路径搜索，选中后读取本土/跨境增值税与抽佣比例
- 商品图片上传到商家后台 `product-pic-bucket`

接口错误、登录失效和平台字段校验失败会直接显示在页面中，不再使用本地模拟草稿或模拟发布成功结果。

## 说明

点击“开始生成”会先重新请求当前店铺的分类树与可用品牌，再通过 `/api/ai/chat`
把最新分类目录交给当前模型选择。请求会明确标记分类目录只用于分类匹配，不是商品
素材或商品事实来源；英文展示文案通过 `category_id`、`brand_id` 与平台原始名称
关联，未匹配的分类、品牌及未知价格、库存保持空白。失败会显示错误并保留已有表单，
系统不再填充演示商品。

支持粘贴文字或 HTML、读取 UTF-8 文本及 CSV。DeepSeek 仍可用于纯文本 AI 编辑，但其媒体能力不满足商品上架流程；选中 DeepSeek 时商品信息生成会在发送请求前明确阻止，需切换到 OpenAI、阿里云百炼、智谱或 Gemini。上传图片和从 HTML/CSV 提取的图片链接都会经过视觉审核，并作为实际图片输入参与商品识别。Excel 请另存为 CSV，商品发布流程暂不解析 PDF 或视频；AI 网关已提供智谱和 Gemini 视频理解入口。商品分析会独立复核生成内容与源图片/文字是否属于同一商品，并再次校验所选类目；不一致会用审核问题自动纠正一次，仍不一致则阻止回填。JSON 文案还会经过独立英文语义审核。轮播图、详情图和规格图支持在用户主动点击后调用图片服务生成，生成时会要求保持参考商品结构、材质、比例和配色一致且不出现文字；不会在分析时自动产生图片生成费用。图片须实际通过视觉审核，整图无字或仅含英文才可返回；原包装、品牌文字和水印也无非英文例外。模型审核仍可能漏检，无法提供像素级零漏检保证。右侧 AI 对话优化通过 `/api/ai/chat` 发送当前表单、素材和选中范围，使用结构化响应返回修改；客户端只回填当前范围允许的字段，越界字段会被忽略并在对话中提示。

Provider 密钥仅在服务端配置，参见 [AI 网关配置](docs/ai-gateway.md)。原 HTML 中的硬编码第三方密钥未迁移至项目。
