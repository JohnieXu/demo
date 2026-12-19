# JSD-002 REASONING：设计决策记录

> 需求号：JSD-002 ｜ updated: 2026-12-19 ｜ owner: JohnieXu
> 输入：`PRD.md`、`JSD-002-需求分析.md`、仓库事实（Phase2 允许读代码）、契约文档（仓外）
> 关联：`开发方案.md` §3 / §4 / §9

## 1. 设计推演六项

| 项 | 结论 |
| --- | --- |
| 新建与复用 | 复用：定位三档 + `round6`、loader 注入模式、自测页 / 参考页结构、`cdp-eval.ps1`。新建：`HomeActivity`、`BridgeWindow` / `WindowStack`、`BridgeParams`、`pay-transit.html`。详见开发方案 §6 |
| 架构 | 入口选择 → 容器（窗口栈宿主）→ BridgeWindow（WebView + 专属桥实例 + 拦截策略）→ AmapJsBridge（12 方法）→ BridgeParams / JsResult |
| 模块拆分 | `bridge/` 只管契约与解析；`window/` 只管 WebView 生命周期与导航；`location/` 不动算法；容器 `MainActivity` 只管编排与状态栏 |
| 关键链路 | 自测：挂载 → 调用 → 回调；联调：C 端 → entry（跨域新文档注入）→ 挂载；支付窗口：pushWindow → 新窗口 → scheme 命中 → 异步唤端 → 自动关窗 / 失败保留；异常：未实现 / 参数 / 白名单 / 未安装 |
| 风险 | 开发方案 §9（R-01~R-07、T-01~T-03） |
| 验证策略 | JVM 单测（解析 / 载荷 / 坐标）+ 自测页一键用例 + 中转页 + 联调清单；模拟器失败口径 + 真机成功口径 |

## 2. 关键决策（候选 / 证据 / 取舍）

### D-01 窗口模型 → 单 Activity + WebView 栈

- **A 单 Activity + WebView 栈**（选用，用户确认）：`FrameLayout` 容器 + 每 WebView 专属桥实例。优势：沿用 JSD-001 容器 UI（地址栏 / 档位 / 状态栏一套）；每窗口独立注入与拦截配置；回调天然回发起窗口；零依赖。劣势：需自行管理栈与 `destroy()`（T-01）。
- B 每 `pushWindow` 一个 Activity：系统返回栈承接 `popWindow`，但容器 UI 需每窗口复制、档位 / 状态栏割裂、`closeWhenLaunch` 需跨 Activity 关窗。
- C Fragment 栈：需 AndroidX，违背零运行时依赖。

### D-02 `pushWindow.url` 开窗前校验白名单（用户确认）

- 证据：程序化 `loadUrl()` 不触发 `shouldOverrideUrlLoading`（Android WebView 行为）；v2 §5.2 要求支付中转域名放行。
- A 校验：不在白名单 → `{ code:-1, errorMessage:'url not allowed by whitelist' }` 不开窗，H5 得到明确错误。
- B 不校验：首载绕过拦截 → 白名单对 `pushWindow` 失效，且未放行域名会白屏。

### D-03 根窗口挂默认前缀、`closeWhenLaunch=false`

- 依据 PRD D6：v2 §5.1 的 `tel:` / `weixin://` / `alipays://` 放行是容器级；H5 拨号桥不可用时 `window.open('tel:')` 兜底需在根窗口直接唤起拨号盘。

### D-04 入参严格度

- `url` 非法 / `interceptUrls` 非数组 / `headers` 非对象 → `-3`（契约违规显式暴露，参考实现应让电信侧看到错误）。
- `closeWhenLaunch` 非布尔 → `false`（v2「仅传 true 时」）；`headers` 值 / 前缀元素 `String.valueOf`（宽松）。

### D-05 `city` 携带方式

- `LocationResult.Success` 增 `city: String = ""` 默认参数：三档 provider 与 `AmapSdk` 反射路径零改动；需求决策 D4 本次不做逆地理。

### D-06 独立 `BridgeParams` + test-only `org.json`

- 内联解析无法 JVM 单测；独立纯 Kotlin 类可用 `testImplementation("org.json:json")` 覆盖矩阵；运行时仍用 Android 自带 `org.json`，不进 APK。

### D-07 拦截顺序：前缀优先

- 证据：`weixin://` 无 host，`BridgeConfig.isAllowed` 必判 false；若白名单在前，scheme 被吞、永远到不了唤端（domains 叶子文档「已知坑」）。

### D-08 异步唤端 / 关窗 + `autoClosed`

- 依据 v2 §5.1「勿在拦截回调内同步销毁 WebView」；`autoClosed` 防重复命中关到上层收银台。

### D-09 `popWindow` 先回调再关窗

- `finish()` / `destroy()` 后 `evaluateJavascript` 可能丢失；先回 `{ code:0 }` 再 post 关窗给页面机会；契约「无需回调」，到达不作硬要求。

### D-10 入口页原生布局

- assets `home.html` 需新增 `@JavascriptInterface` 切换入口（原生配置无法由页面改），违背「不得新增未登记方法」。

### D-11 app-wide 明文放行（demo）

- network security config 对 IP 字面量支持不稳；demo 非生产，`usesCleartextTraffic=true` + AGENTS 记录例外（R-07）。

### D-12 `headers` 记录脱敏

- 只记 key 列表与 `Referer` 值，其他值可能含 token 不落日志（全局规范 §6）。

### D-13 用例编号重排

- JSD-001 SMOKE-01~11 被新用例集替换（PRD 迁移口径），`assets/` 旧证据保留在 JSD-001 目录不删。

### D-14 模板缺口

- 插件缓存无开发方案模板与 native overlay；按 core 骨架 + JSD-001 先例编制，用 `unsop-validate-phase2-plan.mjs` 自检（JSD-001 时为 EXCEPTION，本期脚本可用）。

### D-16 DEBUG 虚拟主机 `demo.local`（Phase3 模块内决策）

- 契约要求 `pushWindow.url` 为 http/https（v2 §4.3），assets 的 `file://` 不能开窗；模拟器又无法访问真实支付中转页。
- 选择：DEBUG 构建用 `shouldInterceptRequest` 把 `https://demo.local/<asset>` 映射到白名单内的 assets 页面（`BridgeConfig.VIRTUAL_ASSETS` 防穿越），并记录真实请求头（`headers` 透传证据）。
- 排除：放宽 `pushWindow.url` 允许 `file://`（违背契约）；对真实 C 端域名做拦截（不可控）。
- 运行时事实：WebView 将 `loadUrl(url, headers)` 的自定义 `Referer` 精简为 origin；微信 H5 支付校验域名，预期满足，联调核实。

### D-15 R-01 事实修正

- Android WebView 默认 `setSupportMultipleWindows(false)`：`window.open(url)` 为同窗口导航而非新窗口，entry 仍可加载；只有 C 端依赖 `opener` / `postMessage` 独立窗口语义时才受影响。需求分析 R-01 的影响描述据此降级，不改需求范围。

## 3. 被澄清的假设与被推翻的前提

| 假设 / 前提 | 结果 | 回写 |
| --- | --- | --- |
| 电信侧可能需要交付物 | 推翻：不交付（A-1） | PRD 非目标 / 需求分析 A-1 |
| 联调或需直达 entry 预设 | 推翻：不加（A-2） | 需求分析 A-2 |
| `window.open` 会导致联调断链 | 修正：同窗口导航可加载 | 开发方案 R-01、本文 D-15 |
| 白名单可覆盖 `pushWindow` 首载 | 推翻：程序化 `loadUrl` 不经拦截 | D-02 |

## 4. 联调核实结论（2026-12-19 真机回填）

| 项 | 结论 |
| --- | --- |
| A-4 `window.open` | 「去办理」为底部面板 + 磁贴，磁贴点击为同 WebView 导航；R-01 关闭 |
| A-5 真机微信 | 微信 / 支付宝均已安装；唤端成功 + `closeWhenLaunch` 自动关窗一次通过 |
| R-02 `externalApp` | C 端未拼接；H5 `isExternalApp()` 桥握手降级命中，仍走外部策略并调用桥（定位已触发）；建议 C 端拼接 |
| AC-9 ④ | H5 首页返回走 `router.push`，未调 `closePage → popWindow`——H5 侧缺口，非容器问题 |

## 5. 待确认事项

| 事项 | 负责人 | 最迟 | 影响 |
| --- | --- | --- | --- |
| TBD-1 支付中转域名 / `Referer` | JohnieXu | 支付全路径联调前 | 中转页加载 |
| TBD-2 C 端 `window.open` 语义 / `externalApp` 拼接 | JohnieXu | 联调首日 | AC-9 ① |
| A-5 真机微信安装 | JohnieXu | Phase3 冒烟 | AC-5 真机口径 |