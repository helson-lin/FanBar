# FanBar 官网部署

Astro 静态站点，Cloudflare Workers 静态资源提供页面；轻量 Worker 保留 Markdown 内容协商、响应头与 `/en` 跳转。`report.getfanbar.com` 是独立的兼容性服务，配置在 `../services/compatibility/`。

Cloudflare 预览地址：<https://fanbar-site.helson.workers.dev>。控制台项目：`fanbar-site`。

## 本地验证与部署

使用 Node.js 24+：

```sh
npm ci
npm run dry-run
npm run test:landing
npm run preview:cloudflare -- --port 8790
```

在另一个终端运行 `npm run test:cloudflare`。该检查覆盖八种语言页面、Markdown 协商、HEAD、API、发现文件、跳转与 404。

```sh
npx wrangler whoami
npm run deploy
npm run test:cloudflare -- https://实际部署地址.workers.dev
```

正式域名 `getfanbar.com` 与 `www.getfanbar.com` 均绑定到 `fanbar-site`，配置记录在 `wrangler.jsonc`。Worker 将 `www` 以 308 永久跳转到主域名，并保留路径与查询参数。2026-10-28 已确认正式首页返回 200、`www` 跳转返回 308，均由 Cloudflare 提供。`workers.dev` 地址保留用于验证。

迁移期间 `vercel.json` 仍是两端共用的 HTTP 规则来源，Worker 仅使用当前已有的精确路径、全局路径和请求头条件。新增其他规则类型时需同步扩展 Worker 并验证。

## 官网语言与发布说明

韩语首页和使用指南位于 `/ko` 和 `/ko/guide`，德语页面位于 `/de` 和 `/de/guide`。两种首页的页脚分别链接到 `README.ko.md` 和 `README.de.md`。发布说明在 `/releases`（英文）和 `/zh/releases`（简体中文）查看。

运行 `npm run data:releases` 可手动从 GitHub 同步已发布版本及其说明。同步后的最新版本也用于首页下载信息和 RSS。

## Cloudflare Git 自动部署

在 Cloudflare Workers 为此项目连接 GitHub 仓库 `helson-lin/FanBar`：

- 根目录：`site`
- 构建命令：`npm run build`
- 部署命令：`npx wrangler deploy`
- 生产分支：`main`
- 构建环境：Node.js 24 或更新版本

需先将本地改动提交并推送后，Git 自动部署才会包含它们。构建会从 GitHub 读取公开发布列表；请求失败时保留仓库内的发布快照。若需在 GitHub Release 发布后立即更新官网，可在既有发布流程中调用 Cloudflare Deploy Hook。
