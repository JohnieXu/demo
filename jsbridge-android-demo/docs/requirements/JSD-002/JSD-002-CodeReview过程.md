# JSD-002 CodeReview 过程

> 需求号：JSD-002 ｜ 阶段：Phase4 ｜ updated: 2026-12-19 ｜ 评审人：JohnieXu（研发自查，小需求单人全流程）
> 对象：Phase3 代码 diff、单测、模拟器冒烟证据、`开发方案.md`（含等价基线表 / 允许变化清单）、`JSD-002-编码完成报告.md`、`JSD-002-提测影响范围.md`
> 结论：**critical 0 / warning 3（已修复）/ info 3（已处理或记录）**；复核后 `assembleDebug` ✅、单测 26/26 ✅、模拟器回归 12/12 ✅

## 一、审查规范来源（knowledge adapter = local）

| 来源 | 位置 | 版本 / 状态 | 采用 |
| --- | --- | --- | --- |
| 全局规范 §4 代码审查标准、§5 AI 生成代码人工确认清单、§6 安全基线 | `AGENTS.md` 全局规范段（同步自 `unsop-core/standards/global-standards.md`，L1） | 2026-12-19 读取；`AGENTS.md` 全局段标记完整 | 审查维度：业务正确性、边界与异常、安全、可维护性；critical 清零、warning 说明处理；§5 五类人工确认 |
| 本仓项目约束 | `AGENTS.md`「JSBridge 契约（方案 A）」「域名白名单」「密钥与安全」「质量门」 | 2026-12-19 已同步 12 项契约 | 硬要求：回调必达且一次、12 方法集、坐标口径、窗口语义、前缀先于白名单、暴露面、凭据不入库、日志脱敏 |
| 等价重构门禁 | `unsop-core/references/equivalent-refactor-gate.md` + `开发方案.md` §5 基线表 | 通用骨架（无 native overlay 等价单位映射） | 逐等价单位核对：协议 / 注入 / 定位 / 坐标 / 拨号 / 剪贴板 / 标题保持；允许变化逐项可追溯 |
| 栈特化审查维度 | `primary=native`，无 native overlay | — | 无 overlay 注入维度；按 core 通用维度执行 |

- 本仓无 `docs/review-standard.md`、未配置 review 类 MCP → 按全局规范 §4「兜底：逐条手工自查并记录结论」执行；**建议补 `docs/review-standard.md`**（沿 JSD-001 HANDOFF 待办）。
- 不采用多角色 / 对抗 / 投票机制。

## 二、审查范围与方法

- Diff：`git status` 本仓 28 项（20 修改 + 新增 `HomeActivity.kt` / `BridgeParams.kt` / `window/` / `activity_home.xml` / `pay-transit.html` / 单测）。
- 方法：逐文件通读 + 对照 §3.5 契约表 / §3.4 拦截顺序 / §5 基线表 / §9 风险；`rg` 引用点核查（`errorMsg` 仅剩反断言、旧按钮 id 无残留、12 方法三处一致、`pay`/`tradePay` 无原生定义）；单测 + 模拟器回归作为运行时证据。

## 三、发现与处理

| # | 级别 | 位置 | 问题 | 证据 / 影响 | 处理 | 复核 |
| --- | --- | --- | --- | --- | --- | --- |
| F-1 | warning | `window/BridgeWindow.kt` `deliver()` | 窗口 `pop` 销毁后，迟到的桥回调（如定位 3.5s 超时回调、`popWindow` 先回调后关窗的竞态）仍会 `evaluateJavascript` 到已销毁 WebView | `WebView.destroy()` 后再调用可能在部分系统上抛异常；回调语义上页面已不存在 | 增 `destroyed` 标志（`@Volatile`），`deliver` 直接丢弃并记日志；`destroy()` 先置位 | 编译 ✅；回归：`popWindow` / 开窗→唤端失败→pop 正常；无 FATAL |
| F-2 | warning | `bridge/BridgeParams.kt` `isHttpUrl()` | 用 `java.net.URI` 严格解析判断 scheme，含中文 / 空格的合法支付链接会被误判为 `-3` | 微信 / 支付宝回调 URL 可能含非 ASCII；误拒会导致收银台开窗失败 | 改为 scheme 前缀正则 `^(?i)https?://.+`；新增单测覆盖中文 / 空格 / `HTTPS://` 空 host | 单测 13/13 ✅；回归：`pushWindow` 含中文 url `code:0` 并被 WebView 百分号编码 ✅ |
| F-3 | warning | `bridge/AmapJsBridge.kt` `getCurrentLocation()` | 直接调用 `provider.requestLocation`，provider 抛异常时会击穿 JavaBridge 线程（进程崩溃）且回调丢失 | 三档 provider 为可插拔边界（高德档反射路径） | try/catch 包裹，异常按 `locationFailure(-1, "LOCATION_PROVIDER_ERROR: …")` 回调 | 编译 ✅；定位 mock 档回归通过 |
| F-4 | info | `tools/cdp-eval.ps1` | 目标窗口被 `popWindow` 关闭后 `CloseAsync` 抛「远端未完成握手」噪音 | 仅影响调试输出 | try/catch 降噪 | 回归输出无异常噪音 |
| F-5 | info | `开发方案.md` §5 基线表 | loader 非定位方法超时码 `-2 → -1`（v2 code 语义）未在允许变化清单显式列出 | 等价审查可追溯性 | 补「JS 门面超时码」允许变化行 | 已回写 |
| F-6 | info | `assets/pay-transit.html` | 「自动关窗」提示按 URL `mode` 推断，并非读取实际 `closeWhenLaunch` 入参 | 仅展示提示，不影响原生行为 | 不改代码；页面文案已标明「模拟」 | 记录 |

**未修复 / 未决项**：无 critical；warning 3 项均已修复并复核；info 3 项已处理或记录。

## 四、等价基线核对（四类证据）

| 等价单位 | 静态 | 请求 | 运行时 | 行为 | 结论 |
| --- | --- | --- | --- | --- | --- |
| 协议（`call` / `__amapNative` / `__jsbCallbacks` / 回调必达一次） | ✅ `loader.js` + `AmapJsBridge.kt` 对照 | N/A（无后端） | ✅ 自测页 09 / 10 未实现与缺参均回调 | ✅ 回调一次（`settled` 标志） | 通过 |
| 注入（每文档、幂等） | ✅ `BridgeWindow` `onPageStarted` + `onPageFinished` | N/A | ✅ 跳 `demo.local` 新文档后桥挂载 | ✅ | 通过 |
| 定位三档 / 坐标口径 | ✅ provider 零改动 + `round6` | N/A | ✅ 自测页 03（`118.089425, 24.479833`） | ✅ `CoordinateConverterTest` 6/6 | 通过 |
| 拨号 / 剪贴板 / 标题 | ✅ 实现与 JSD-001 一致 | N/A | ✅ 自测页 04 / 05；手动 13 | ✅ | 通过 |
| 回调错误键 / 定位载荷 / `getSystemInfo` 载荷 / `popWindow` / 白名单 / 容器 UI / 自测页 / 超时码 | ✅ 均对应允许变化行 | N/A | ✅ 截图与自测页 | ✅ | 已批准差异 |

## 五、AI 生成代码人工确认清单（全局规范 §5，提交前人工逐项确认）

| 项 | 本需求核对点 | 建议 |
| --- | --- | --- |
| 复杂业务逻辑 | 12 项契约逐字对齐 v2 / v1（§3.5）；窗口语义 / 拦截顺序与 domains 规则一致 | 人工抽查 `AmapJsBridge.kt` 与 `BridgeWindow.kt` |
| 边界与异常 | 回调必达 / 超时 / 空参 -3 / 白名单拒绝 -1 / 未安装唤端 / 窗口销毁后回调 / provider 异常 | 已覆盖并有运行时证据 |
| 安全 | 暴露面 12 方法；三处白名单校验；虚拟主机仅 DEBUG 且资产白名单；凭据不入库；日志脱敏；明文 http 为 demo 例外 | 确认明文例外与虚拟主机可接受 |
| 兜底冗余 | `destroy()` 的 `runCatching`、`launchExternal` 捕获 `Throwable`、`BridgeParams.obj` 容错均有边界理由；无重复逻辑 | 无过度防御 |
| 副作用 | 仅 `jsbridge-android-demo/`；h5 仓未改；仓内 lynx-demo 等既有改动未触碰 | 提交时核对范围 |

## 六、置信度分流

见 `JSD-002-模块置信度清单.md`：阈值 0.8；15 个模块全部 ≥ 0.8 → **免人工 sign-off（闸门口径）**；最低为 `window/BridgeWindow.kt` 0.81（重点回归模块：真机微信「唤端成功 + 自动关窗」口径待人工）。§5 清单为独立强制项，待人工在提交前确认。

## 七、人工干预记录

| 时间 | 场景 | 结论 |
| --- | --- | --- |
| 2026-12-19 | Phase4 自查 | 无人工干预；F-1~F-5 由研发自查修复并复核 |
| 待办 | 真机 sign-off（AC-9 / A-5）与 §5 清单确认 | 待人工 |