# 私有仓库客户端下载

项目仓库是私有仓库，网页端不能直接保存 GitHub Token。客户端下载通过 Cloudflare
Pages Function 代理 GitHub Release：

```text
GET /api/client-download/latest
GET /api/client-download/v0.1.4/windows
GET /api/client-download/v0.1.4/macos-arm64
GET /api/client-download/v0.1.4/macos-amd64
GET /api/client-download/v0.1.4/linux
```

`latest` 会检查最近的 Release，只选择 Windows x64、macOS Intel、macOS Apple
Silicon 和 Linux x64 四个安装包都已经上传的版本。新版本仍然缺少任一安装包时，接口
继续返回上一个完整版本；上传状态不是 `uploaded` 或大小为零的资产也不会被选中。

## Cloudflare Pages 配置

1. Pages 项目的仓库根目录需要保留 `functions/`，静态资源输出目录为 `build/web`。
2. 在 Pages 项目的 `Settings > Environment variables` 中添加加密变量
   `GITHUB_TOKEN`。
3. GitHub Token 使用 Fine-grained token，只授予 `Jengro777/tos-agent` 仓库的
   `Contents: Read` 权限。
4. 可选设置 `GITHUB_OWNER` 和 `GITHUB_REPO`，默认值分别为 `Jengro777` 和
   `tos-agent`。

Cloudflare 仪表盘直接上传静态文件时不支持 Pages Functions。包含下载接口的项目需要
使用 Git 集成，或者从仓库根目录通过 Wrangler 部署：

```bash
npx wrangler pages deploy build/web --project-name=<pages-project-name> --branch=main
```

Web 构建默认请求同域接口 `/api/client-download/latest`。桌面客户端构建需要把
`CLIENT_DOWNLOAD_ENDPOINT` GitHub Actions 仓库变量设置为完整的公开接口地址：

```text
https://<pages-domain>/api/client-download/latest
```

例如：

```bash
flutter build windows --release \
  --dart-define=CLIENT_DOWNLOAD_ENDPOINT=https://download.example.com/api/client-download/latest
```

## 发布顺序保证

- 版本号没有变化时不会构建或发布安装包。
- 新版本的桌面和 Web 构建全部完成后，现有工作流才会创建 GitHub Release。
- 即使 Release 创建后仍有文件正在上传，下载接口也必须检测到全部桌面安装包后才把
  它作为最新版本返回。
- 下载地址携带具体 tag，用户打开某个版本的链接后不会在下载过程中切换到另一个版本。
