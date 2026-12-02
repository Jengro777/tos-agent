# 客户端下载与 Cloudflare 发布

项目仓库是私有仓库，网页端不能保存 GitHub Token。下载接口由仓库根目录的
`functions/` 通过 GitHub API 代理 Release 资产。

```text
GET /api/client-download/latest
GET /api/client-download/v<version>/windows
GET /api/client-download/v<version>/macos-arm64
GET /api/client-download/v<version>/macos-amd64
GET /api/client-download/v<version>/linux
```

`latest` 只选择 Windows x64、macOS Intel、macOS Apple Silicon 和 Linux x64
安装包均为 `uploaded` 且大小大于零的 Release。新版本未完整上传时会返回上一个完整
版本。

## 客户端主动检查更新

客户端启动后会请求同域的 `GET /api/client-download/latest`，将接口返回的版本与
编译时写入的 `APP_VERSION` 做数字版本比较。发现更高版本时，应用会弹出更新提示。
桌面客户端根据当前操作系统和 CPU 架构提供对应的完整安装包；Web 端提示用户刷新
当前页面以加载最新网页版本。当前已是最新版本、开发构建（版本号为 `dev`）或检查
请求失败时不会显示提示，也不影响正常使用。

自动检查只提示一次，用户选择“稍后提醒”后可继续使用当前版本。桌面端点击“立即
更新”会打开系统浏览器下载当前平台安装包，完成安装并重新启动应用后生效；Web 端
点击“刷新页面”会重新加载网页。应用不会在后台静默替换正在运行的客户端。

## 严格发布规则

Cloudflare 不监听 `main` 自动构建。发布入口是以下 GitHub Actions 工作流：

1. 主发布工作流仅在 `pubspec.yaml` 被修改时启动。
2. 监听 `main` 的 `push`，PR 合并和直接提交到 `main` 使用同一套发布流程。
3. 比较当前版本和本次推送前 `main` 的版本。
4. 版本没有变化时，测试、打包、GitHub Release 和 Cloudflare 部署全部跳过。
5. 版本发生变化时，使用固定 Flutter SDK `3.50.0` 打包。
6. 应用版本和所有安装包版本都从 `pubspec.yaml` 读取，不接受 Cloudflare 或
   GitHub 自动生成的其他版本号。
7. Web 构建成功后，先上传已经由 GitHub Actions 构建好的 `build/web` 到
   Cloudflare Pages；Pages 部署与 Windows、Linux 打包并行执行。
8. GitHub Release 等待 Cloudflare Pages 部署和全部主发布包都成功后创建。
9. 需要 macOS 时，手动运行 `Build macOS release` 工作流。它从指定 Release
   标签构建 Intel 和 Apple Silicon 包，成功后直接上传到对应的 GitHub Release。

Web 使用 Flutter 3.50 的 WASM 生产构建，同时生成 JavaScript fallback。
`web/flutter_bootstrap.js` 为 Chromium、Safari 和 Firefox 启用 WASM；
`web/_headers` 为 Cloudflare Pages 配置 COOP/COEP、WASM MIME 类型和内容哈希缓存策略。

Flutter SDK 版本在 `.github/workflows/ci.yml`、
`.github/workflows/release.yml` 和 `.github/workflows/macos-release.yml` 中保持相同：

```yaml
env:
  FLUTTER_VERSION: "3.50.0"
```

应用版本只由 `pubspec.yaml` 的 `version` 决定。例如 `version: 1.2.3` 的主发布会生成：

```text
v1.2.3
tospino-agent-v1.2.3-windows-amd64-setup.exe
tospino-agent-web-v1.2.3.zip
tospino-agent_1.2.3_amd64.deb
```

手动运行 macOS 工作流后，同一 Release 会补充：

```text
tospino-agent-v1.2.3-macos-amd64.zip
tospino-agent-v1.2.3-macos-arm64.zip
```

## Cloudflare Pages

Cloudflare Pages 项目只接收 GitHub Actions 上传的预构建文件，不执行 Flutter
构建。Pages 项目需要提前创建一次：

```bash
npx wrangler pages project create tos-agent --production-branch main
```

项目已存在后，工作流会直接上传预构建 Web，不再重复创建项目。

在 GitHub 仓库的 `Settings > Secrets and variables > Actions` 配置：

```text
CLOUDFLARE_ACCOUNT_ID=<secret>
CLOUDFLARE_API_TOKEN=<secret>
CLOUDFLARE_PAGES_PROJECT=tos-agent
```

`CLOUDFLARE_API_TOKEN` 需要 Cloudflare Pages `Edit` 权限。

工作流在直接推送到 `main` 或 PR 合并产生 `main` 推送、版本号发生变化，并且 Web
构建成功后执行：

```bash
npx wrangler pages deploy build/cloudflare-web \
  --project-name=tos-agent \
  --branch=main
```

Cloudflare Pages 项目的运行时变量中还需要添加加密变量：

```text
GITHUB_TOKEN=<Fine-grained Token>
```

该 Token 只需要 `Jengro777/tos-agent` 仓库的 `Contents: Read` 权限，用于下载接口
读取私有 Release。

`web/_headers` 会随 `build/web` 一起上传。Cloudflare Pages 必须保留该文件，否则
WASM 多线程会回退为单线程，哈希资源也无法获得预期的长期缓存。

## 桌面客户端下载地址

Web 端自动请求同域接口，桌面客户端默认使用：

```text
https://tos-agent.pages.dev/api/client-download/latest
```

使用自定义域名时，可通过 GitHub Actions Repository Variable
`CLIENT_DOWNLOAD_ENDPOINT` 覆盖：

```text
https://<custom-domain>/api/client-download/latest
```

## 注意

- 不要在 Cloudflare Git 集成中开启自动生产部署。
- 不要使用 Cloudflare 仪表盘拖拽上传包含下载接口的项目；Pages Functions 需要通过
  当前工作流的 Wrangler 部署。
- Cloudflare 构建命令和部署命令都不需要配置。
