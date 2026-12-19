# 窗口导航栏：`pushWindow` 新窗口的原生栏显隐与标题来源（`title` / `hideBar=1` / `h5Title=1`）

> owner: JohnieXu
> updated: 2026-12-19
> related: ../../ARCHITECTURE.md「窗口栈与导航拦截」、../../../AGENTS.md「契约关键约定」6 / 8、../../requirements/JSD-003/{PRD,开发方案}.md、./唤端拦截-interceptUrls.md
> 来源：JSD-003（用户裁决参考中旅 Flutter 体系通过 query 控制导航栏）；电信侧支持口径待确认（PRD TBD-2）

## 1. 结论（一句话）

`pushWindow` 新开的窗口**可以有**一条原生导航栏（仅返回键 + 标题），是否显示与标题来源由五级优先级决定；**根窗口永不建栏**（专区 H5 自绘导航，避免双栏）。

## 2. 五级优先级（从高到低，命中即停）

| 优先级 | 条件 | 结果 | 依据 |
| --- | --- | --- | --- |
| ① | 调试面板「pushWindow 导航栏」总闸 = 关 | 无栏（覆盖一切） | 联调对照电信无栏形态（REQ-012） |
| ② | `pushWindow.url` query 带 `hideBar=1` | 无栏（即使传了 `title`） | 中旅口径：收银台 / 自绘导航页 `hideBar=1` 隐藏原生栏 |
| ③ | `pushWindow.title` 非空 | 有栏，标题 = `title`（固定，不随网页标题变） | v2 §4.3「新 WebView 导航栏标题」；中旅 `OPEN_PAGE` 按 `title` 生成原生头 |
| ④ | `pushWindow.url` query 带 `h5Title=1` | 有栏，标题取网页标题（`document.title`，持续跟随 SPA 路由） | v2 §4.3「未传时可取网页标题」；中旅营销页透传 `h5Title=1` |
| ⑤ | 其余（无 `title`、无 query） | 无栏 | 中旅「不传 title 丢失导航头」同构 |

## 3. 参数组合冲突（显式 > 隐式；URL 自描述 > 调用方参数）

| 组合 | 结果 | 理由 |
| --- | --- | --- |
| `title` + `hideBar=1` | 无栏；`title` 仅记日志 | 页面自绘导航时原生栏无处显示标题 |
| `title` + `h5Title=1` | 有栏，标题 = `title` | 同为标题来源，显式入参优先；`h5Title=1` 被忽略（中旅侧优先级未知，联调核对） |
| `hideBar=1` + `h5Title=1` | 无栏 | `hideBar` 覆盖一切 |
| 三者皆无 | 无栏 | 中旅同构 |

职责分层：`title`（params）管「标题写什么」；`hideBar`（query）管「栏要不要」；`h5Title`（query）管「标题从哪取」。`title` 与 `hideBar` 正交，`title` 与 `h5Title` 在同一维度靠优先级裁决。

## 4. 与中旅 Flutter 体系的对照（口径来源，仓外只读）

| 项 | 中旅（h5-journey-monorepo 证据） | 本 demo |
| --- | --- | --- |
| 原生头生成 | `OPEN_PAGE` `name='/web?url=…&title=…'`，有 `title` 才有原生头，不传丢头（`host-navbar-visibility-caliber.md` §2、`webviewNavigation.js`） | ③ / ⑤ 同构；`title` 为结构化入参 |
| 隐藏原生栏 | `goCashier` 拼 `hideBar=1`（`shared/utils/src/utils/cashier.ts`、`docs/domains/pay/README.md`） | ② 同构 |
| 取网页标题 | 营销页透传 `h5Title=1`（h5 侧不消费，Flutter 侧定义） | ④ 按用户口径采用（显示原生栏、标题取网页标题） |
| 专区根页 | H5 自绘导航（`setH5NavBarSelfDrawn`） | 根窗口永不建栏 |

## 5. 与 v2 契约的关系

- `title` 为 v2 §4.3 正式入参（电信侧均需支持）；`hideBar` / `h5Title` 为 **URL query 约定**，不改 v2 入参结构，v2 §5.3-2 要求 WebView 保留 query，故不违约；query 原样透传给页面，demo 不剥离。
- v2 §5.3-1「电信是否展示原生导航栏」为待确认项：demo 以面板总闸提供「有栏 / 无栏」对照形态，不替双方拍板。
- 返回键：导航栏返回键与系统返回键**同一逻辑**——面板打开先关面板；top 后退列表 `currentIndex > 0` → 页面侧 `history.back()`（v2 §5.3-3「H5 页面内部返回由 history.back() 处理」）；栈 >1 → 关窗；根窗口 → 关容器。
- `setTitle`（v1 §4.10.1）：更新**发起调用窗口**的栏标题；无栏窗口仅记日志（不造栏）。

## 6. demo 实现约定

- 规则纯函数 `window/NavBarPolicy.kt`（`resolve(masterOn, title, url): NavBarSpec(show, title, followPageTitle, reason)`），JVM 单测 14 例锚定上表；query 解析用纯字符串（`android.net.Uri` 在 JVM 为 stub），只认 `key=1`（URL 解码后严格等于 "1"），query 取 `?` 与 `#` 之间。
- 窗口根布局 `rootView = MaterialToolbar(可选) + WebView`，`WindowStack` 以 `rootView` 为单位 add / remove；`h5Title=1` 模式挂 `WebChromeClient.onReceivedTitle` 持续跟随。
- 总闸 `WindowStack.masterNavBarEnabled`，面板开关写入，**只影响之后新开的窗口**，会话内有效不持久化。
- Toolbar 须显式 `MATCH_PARENT` + `colorSurface` 背景（`LinearLayout.addView` 默认 `WRAP_CONTENT`，否则透出下层窗口）。

## 7. 运行时事实（JSD-003 真机 Redmi K30 / Android 12）

- 四档均验证：`title` 有栏 / `hideBar=1` 无栏且 query 保留 / `h5Title=1` 有栏标题=网页标题 / 无参无栏；`setTitle` 有栏更新、无栏仅日志；总闸关 / 开各验一次（`requirements/JSD-003/assets/device/phase3-u04-*`、`smoke-19~22-*`）。
- `h5Title=1` 窗口：栏标题与页面 `<h1>` 视觉重复（中转页自绘标题），观感问题，不改页面（PRD R8）。
- `history.pushState` 不使 WebView 后退列表新增条目（同文档导航），跨文档 `location.href` 导航才有；返回键对 SPA 内部 `history.back()` 的处理由 H5 自行负责（popstate）。

## 8. 待确认

| # | 事项 | 负责人 | 最迟决策点 |
| --- | --- | --- | --- |
| TBD-2 | 电信侧是否识别 `hideBar` / `h5Title` query；v2 §5.3-1 原生栏最终口径；`title` + `h5Title=1` 的优先级 | JohnieXu ↔ 电信侧 | 电信容器联调前（H5 可用 `title` 入参兜底有栏） |

## 9. 相关代码

- `app/src/main/java/io/github/joniexu/jsbridgedemo/window/NavBarPolicy.kt`、`window/BridgeWindow.kt`（`buildRootView` / `setNavBarTitle`）、`window/WindowStack.kt`（`masterNavBarEnabled` / `onBackPressed`）、`bridge/AmapJsBridge.kt`（`setTitle`）
- 自测页手动 19~22（`assets/test.html`）：四档对照；自动 12 用例传 `title` 走有栏路径