# 宿主容器与安全 业务域

> owner: JohnieXu
> updated: 2026-12-19（JSD-003 补实：窗口导航栏 / 返回键 / edge-to-edge；JSD-004：入口页主次卡片 / 胶囊 FAB / 面板四卡 / 状态栏）
> related: ../../ARCHITECTURE.md, ./唤端拦截-interceptUrls.md, ./窗口导航栏-hideBar-h5Title.md
>
> 本文件是该业务域的**导航页**（≤100 行）。详细规则拆到同目录的叶子文档，每篇 ≤1000 行。

## 域职责

承载 H5 的 Android WebView 宿主行为：多窗口栈、页面导航放行（域名白名单）、scheme 唤端拦截、loader.js 注入时机与 `addJavascriptInterface` 暴露面控制。桥方法契约本身（方法集 / 入参 / 回调形态）见「JSBridge 通道」域。

## 核心概念 / 术语

| 术语 | 含义 |
| --- | --- |
| 域名白名单 | `BridgeConfig.PAGE_WHITELIST`，只管主框架页面加载，不管 XHR |
| 拦截前缀 `interceptUrls` | `pushWindow` 入参，按 URL 前缀命中后取消加载并交系统唤端，见 `./唤端拦截-interceptUrls.md` |
| `closeWhenLaunch` | 唤端成功后是否自动关闭本次 `pushWindow` 新开的 WebView（可选，默认 `false`） |
| 窗口栈 | 单 Activity 内多个 WebView；一个窗口 = 一个 rootView（可选 MaterialToolbar + WebView）+ 一个绑定该 WebView 的原生桥实例 |
| 窗口导航栏 | `pushWindow` 新窗口顶部的原生栏（仅返回键 + 标题）；根窗口永不建栏；显隐按五级规则：面板总闸关 → `url` query `hideBar=1` → `title` 非空 → `h5Title=1` → 无栏（JSD-003，口径参照中旅 Flutter 体系） |
| 调试面板 / FAB | 容器页调试能力在胶囊 FAB「调试」（数字未读）→ BottomSheet 面板（头部「返回入口」+ 地址 / 定位 / 窗口 / 日志四卡），WebView 占满可用区域（JSD-003 建立，JSD-004 重排）；入口选择页为「主次卡片」+ 可折叠联调说明（JSD-004） |
| 联调放行 | 联调入口与自测入口共用同一白名单（JSD-002 决策），支付中转域名手工维护 |

## 关键业务规则（索引）

- 唤端拦截（`interceptUrls`）：前缀匹配、顺序先于白名单、按窗口独立配置、异步唤端 / 关窗 → 见 `./唤端拦截-interceptUrls.md`
- 窗口栈 / 返回键 / `pushWindow` 白名单校验：见 `../../ARCHITECTURE.md`「窗口栈与导航拦截」与 `../../requirements/JSD-002/开发方案.md` §3.3–3.4
- 窗口导航栏（`title` / `hideBar=1` / `h5Title=1` 五级规则、组合冲突、`setTitle`、总闸）：见 `../../AGENTS.md`「契约关键约定」8 与 `../../ARCHITECTURE.md`「窗口栈与导航拦截」，详见 `./窗口导航栏-hideBar-h5Title.md`（含五级规则、组合冲突、中旅口径对照、TBD-2）
- 返回键语义：面板打开 → 先关面板；top 后退列表 `currentIndex > 0` → 页面侧 `history.back()`；栈 >1 → 关窗；根窗口 → 关容器（不用 `canGoBack()` / `goBack()`，见已知坑）
- 白名单与注入时机：`bridge/BridgeConfig.kt`（三处校验）、`window/BridgeWindow.kt`（每窗口每文档注入）；历史口径见 `../../requirements/JSD-001/开发方案.md` §5.4

## 边界与禁区

- 白名单只管页面加载不管 XHR，接口域名无需配置。
- 唤端成功 ≠ 支付成功；支付结果以 H5 回前台后查单为准，原生不回传支付结果、不解析支付参数。
- 不得新增未登记的 `@JavascriptInterface`；暴露面依赖域名白名单（见 JSD-001 不支持能力清单「已识别风险」）。

## 已知坑

- 前缀拦截若排在白名单判断之后，`weixin://` 等 scheme URL 会先被白名单（非 http、无 host）吞掉，永远走不到唤端 → 见叶子文档「demo 实现约定」。
- 该 WebView 对 JS 触发的导航 `canGoBack()` 可能返回 false、`goBack()` no-op（后退列表却有条目）→ 返回键判定用 `copyBackForwardList().currentIndex > 0`、执行用 `history.back()` → `../../retro/2026-12-19-webview-返回键canGoBack不可靠改用history.back.md`。
- Android 15+（API 35+）强制 edge-to-edge，WebView 会压到状态栏下 → 根布局 `fitsSystemWindows`；「WebView 占满」须在 API 35+ 模拟器用 dump 复核 → `../../retro/2026-12-19-api35-edge-to-edge强制需fitsSystemWindows.md`。
- 调试面板（BottomSheet 内 `NestedScrollView` + 日志 `ScrollView`）在内层用 `fullScroll()` 会把焦点交给可选中文本，小屏（内容超屏）开面板时顶部「返回入口」被顶出窗口 → 日志滚底用不取焦点的 `scrollTo()`；面板改动须在 `Small_Phone` 走查 → `../../retro/2026-12-19-bottomsheet-nestedscrollview-焦点滚动顶出头部.md`（JSD-004）。
- 滚动容器嵌套内外都用 `NestedScrollView`（内层普通 `ScrollView` 会被外层抢滚动）；日志文本不用 `textIsSelectable`（吞拖动）；开面板不自动弹软键盘 → `../../retro/2026-12-19-material容器UI坑合集.md` 坑 5 / 坑 6（JSD-004）。

## 相关代码入口（JSD-002 / JSD-003）

- `app/src/main/java/io/github/joniexu/jsbridgedemo/window/NavBarPolicy.kt` — `pushWindow` 导航栏五级规则（纯函数，JVM 单测）
- `app/src/main/java/io/github/joniexu/jsbridgedemo/log/StatusLog.kt` — 调试日志环形缓冲 / 时间戳 / 未读 / logcat 同步

- `app/src/main/java/io/github/joniexu/jsbridgedemo/window/BridgeWindow.kt` — 窗口 rootView（可选 MaterialToolbar + WebView）、导航拦截、注入、销毁、DEBUG 虚拟主机
- `app/src/main/java/io/github/joniexu/jsbridgedemo/window/WindowStack.kt` — 窗口栈、导航栏总闸、返回键（后退列表 + `history.back()`）
- `app/src/main/java/io/github/joniexu/jsbridgedemo/MainActivity.kt` — 容器编排（全屏 WebView / 胶囊 FAB / 调试面板 / 返回键）、`onDestroy` 释放；`ui/UrlDisplay.kt` — 面板副标题 URL 简写（JSD-004）
- `app/src/main/java/io/github/joniexu/jsbridgedemo/bridge/BridgeConfig.kt` — 白名单 / 默认前缀 / DEBUG 主机

## 相关接口

- 无后端接口；契约为宿主原生能力，仓外真源：h5-journey-monorepo《电信APP能力接入方案-对外v2.md》§二 / §四 / §五。