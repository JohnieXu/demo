# johniexu-demo（多技术栈 demo 试验场）Agent 规则

> owner: johniexu（待确认）
> updated: 2026-10-27
> 本文件是本仓库 AI 规则的**唯一真源**。

<!-- global:start 由 standards/global-standards.md 同步，勿手工修改 -->
<!-- global:end -->

## 一、本仓库技术形态
- 项目：johniexu-demo —— 包含一系列用于测试、原理分析、方案验证的 demo，持续更新（根目录无统一 package.json，每个子目录是独立项目）
- 技术栈（多栈并存，按子目录区分）：
  - Lynx 跨端：lynx-demo / lynx-web-demo / lynx-stack / lynx-android-demo / lynx-macos-demo / lynx-windows-demo / lynx-windows-cmake-demo / lynx-refresh-bug（rspeedy + @lynx-js/react + pnpm workspace）
  - Web 前端：lit-demo / quill-editor / webpack / webpack-project-base / nuxt-babel / babel-plugin-import-demo / tsconfig-paths / trae-demo / uipro-demo / johniexu-demo / mobile-layout 等（Vue / Lit / webpack / nuxt 等）
  - WebAssembly：webassembly / dominantcolor_demo（Go → Wasm）、assemblyscript_demo
  - 其他语言：go-web-demo / grpc-demo（Go）、cpp-demo（C++）
  - 工具/基建：bundler-tools / babel / diy-mcp（含 pnpm workspace 的 MCP 服务）
  - 算法：algorithm（手写基本算法）
- 运行环境：各子项目独立配置；lynx 系使用 pnpm workspace（如 lynx-demo、lynx-refresh-bug、diy-mcp）；Node 版本待确认
- 常用命令（以 lynx-demo 为例，各子项目脚本不同，进入子目录后以其 package.json 为准）：
  ```bash
  pnpm dev        # rspeedy dev
  pnpm build      # rspeedy build
  pnpm test       # vitest run
  pnpm lint       # eslint .
  pnpm mock       # node mock/server.mjs
  ```
- 目录结构（根目录职责划分，均为并列的独立 demo 项目）：
  ```
  lynx-*          Lynx 跨端容器相关 demo（含 Android/macOS/Windows 原生壳与 Web 平台）
  *-demo          各技术方案验证 demo（expo / grpc / lit / tsdoc / westore 等）
  webpack* babel* bundler-tools  构建工具链原理分析与自定义配置验证
  webassembly / assemblyscript_demo / dominantcolor_demo  Wasm 相关验证
  algorithm       手写算法练习
  assets          仓库静态资源（如 README 引用的图片）
  ```

## 二、本仓库特有规范 / 对全局的覆盖
- 本仓库是 demo 集合，**修改任一子项目前先确认其独立的技术栈与脚本**，不要套用其他子项目的命令
- 部分子项目使用 pnpm workspace（存在独立 pnpm-workspace.yaml），依赖以 `workspace:*` 关联，需在其 workspace 根目录安装
- 已配置 MCP：Apifox（新旅行API文档，project=6446390）、Figma（Framelink），`.mcp.json` 在仓库根
- 子项目间无共享构建/发布流程，无统一 lint/test 门禁（待确认）；产物构建机制见下方“产物构建（GitHub Actions）”
- 与全局规范的差异：待确认

## 产物构建与 Release（GitHub Actions）

- 产物构建与 Release 采用“子项目自治 + 每个子项目独立 workflow”；当前已接入 `jsbridge-android-demo` 和 `jsbridge-ios-demo`。
- 完整流程见 `docs/ci/artifacts.md`。
- `jsbridge-android-demo` 产物为 debug APK，构建命令是 `./gradlew :app:assembleDebug :app:testDebugUnitTest`，artifact 名称是 `jsbridge-android-demo-debug-apk`。
- `jsbridge-ios-demo` 产物为未签名 IPA，先执行 `xcodegen generate`，再运行 iOS Simulator 单测与 `xcodebuild archive`（`CODE_SIGNING_ALLOWED=NO`），artifact 名称是 `jsbridge-ios-demo-unsigned-ipa`；真机侧载使用 Sideloadly / AltStore / SideStore 重签，不接入蒲公英安装链路。
- 产物只上传到 GitHub Actions Artifacts，不提交进 Git；长期留存版本通过 `jsbridge-android-demo/v*` 或 `jsbridge-ios-demo/v*` tag 触发 GitHub Release。
- Release 产物名分别为 `jsbridge-android-demo-<version>-debug.apk` 与 `jsbridge-ios-demo-<version>-unsigned.ipa`；后续 Go / 其他子项目按该机制新增独立 workflow，不改用根目录统一构建。

## Stack Overlay
- primary: none（多栈 demo 集合，无单一主栈）
- secondary: [lynx, web, wasm, go]
- knowledge-adapter: local
- runtime-smoke: none
- design-source: figma
- ui-mode: none

## 浏览器 / Chrome DevTools MCP 环境（2026-11-12 修复记录）
- 本机无系统级 Chrome（`/opt/google/chrome/chrome` 不存在且不可写，无免密 sudo）。
  用户态解包 Chrome：`/home/xu/opt/chrome-extract/opt/google/chrome/chrome`（v157），
  配套库目录 `/home/xu/opt/chrome-libs/usr/lib/x86_64-linux-gnu`（NSS/ALSA 等）。
- 启动包装器 `/home/xu/opt/chrome-bin/chrome`：设置 `LD_LIBRARY_PATH` 后 exec 真实二进制。
- chrome-devtools-mcp 全局配置文件 `/home/xu/.config/cd4a/config.json`（chrome-devtools-mcp 自身的
  配置发现位置，进程启动时读取）指向包装器，键：executablePath/headless/isolated/viewport；
  对持久化 MCP 设置之外的进程同样生效。
- 会话内 MCP 进程若在该配置创建前启动：kill 掉旧进程，SDK 会在下次工具调用时
  自动按新配置 respawn（本会话即用此方法恢复）。
- 完整调研与验证记录见 `docs/retro/chrome-mcp-env-verification.md`：
  chrome-devtools-mcp（无头全链路 ✅ / 有头经 /api/mcp/test ✅）、
  browser_mcp 控制 Windows Chrome（✅）、SDK 包装层 pageId/timeout schema 冲突及绕过方法。


## 三、业务与文档指路牌
- 业务规则见 `docs/domains/`
- 系统架构见 `docs/ARCHITECTURE.md`
- 历史坑见 `docs/retro/`
- 需求档案见 `docs/requirements/`（每个需求号一个目录）
- 团队知识库：通过 knowledge adapter 检索（具体接入方式见 `AGENTS.md` 第二节）
