# JSD-003 Code Review 过程

> 需求号：JSD-003 ｜ 日期：2026-12-19 ｜ 评审人：JohnieXu（单角色：研发自审）｜ 阶段：Phase4
> 对象：代码 diff（`app/` 11 个变更文件 + 7 个新增）、单测 46/46、`JSD-003-编码完成报告.md`、`JSD-003-提测影响范围.md`、`开发方案.md` §6 基线表

## 1. 审查规范来源

| 来源 | 路径 / 位置 | 更新 | 采用 |
| --- | --- | --- | --- |
| knowledge adapter `local` | `AGENTS.md` 全局规范段 §4（代码审查标准）§5（AI 代码人工确认清单）§6（安全基线）+ 本仓「契约关键约定」1~8 / 白名单 / 密钥与安全 | 2026-12-19 | 审查维度、分级、放行条件 |
| 等价重构门禁 | unsop-core `references/equivalent-refactor-gate.md` 通用骨架 + `开发方案.md` §6 基线表 / 允许变化清单 | — | 四类证据（静态 / 真实请求 / 运行时视觉 / 用户行为）逐单位核对 |
| `docs/review-standard.md` | 不存在 | — | 按全局规范逐条手工自查（与 JSD-002 同口径） |
| stack overlay 审查维度 | `primary=native` 无 overlay | — | 无栈特化维度 |

## 2. 审查维度与结论

| 维度 | 检查内容 | 结论 |
| --- | --- | --- |
| 方案落地一致性 | REQ-001~012 ↔ 代码落点；§6 基线表 13 行逐项核对（已回填四类证据）；允许变化清单之外无变化（方法默认值 / 坐标 / 注入 / 回调次数 / 白名单 / 拦截顺序 / 根窗口无栏均未动） | ✅ 一致；7 项 Phase3 补充决策（D-13~D-15 及小项）均已同步方案 / REASONING / 进度 |
| 契约 | 12 方法签名 / 回调 / `JSBridgeKeys` 不变；无新增 `@JavascriptInterface`；`setTitle` 语义符合 v1 §4.10.1；`hideBar` / `h5Title` 为 URL query 约定，不改 v2 入参 | ✅ |
| 边界与异常 | 后台线程 → UI 切换沿用；面板打开时 Activity 销毁 → `onDestroy` dismiss；剪贴板失败 → Toast；网页标题空 → 空白不崩；日志超 200 丢最旧；总闸只影响新窗 | ✅；F-1 / F-2 为加固项（见 §3） |
| 安全 | 日志脱敏口径沿用（号码只记存在、剪贴板只记长度、支付参数不落日志、`headers` 只记 key 与 `Referer`）；新增日志仅含导航栏决策 / 返回键决策 / 标题文本，无敏感数据；`evaluateJavascript` 为固定字符串无注入面；Material 为已知库 | ✅ |
| 冗余 / 副作用 | 无过度防御；F-1 / F-2 为必要加固而非冗余；未改需求范围外公共逻辑（`BridgeConfig` / `BridgeParams` / `JsResult` / `location/*` / `loader.js` 零改动） | ✅ |
| 可维护性 | `MainActivity` 362 行（< 800）；职责分层：`log/` 日志、`window/` 视图与规则、`bridge/` 契约；注释含决策依据 | ✅ |
| 等价重构四类证据 | 静态：diff + 46 单测；真实请求：CDP 桥调用结果（定位 / 拨号 / pushWindow / popWindow）；运行时视觉：真机 45 + 模拟器 3 张截图 / dump；用户行为：adb tap / swipe / keyevent 驱动的手动项 13~22 与面板 14 项 | ✅ 齐全 |

## 3. 发现与处理

| # | 级别 | 位置 | 问题 | 影响 | 处理 | 复核 |
| --- | --- | --- | --- | --- | --- | --- |
| F-1 | info | `log/StatusLog.kt` `append` | `unreadCount++` 在锁外，JavaBridge 线程与主线程并发追加可能丢计数 | 仅徽标提示（不显示数值） | 自增移入 `synchronized(lock)` | `StatusLogTest` 6/6；真机徽标显示正常 |
| F-2 | info | `MainActivity.kt` `setupFab` | `coerceIn(0f, parent.width - fabWrap.width)` 在极端窄窗口 min > max 抛 `IllegalArgumentException` | 理论崩溃（手机上不可达） | `maxOf(0f, …)` 兜底 | 真机拖动贴边正常 |
| F-3 | info | `window/BridgeWindow.kt` | `toolbar` 声明在 `rootView` 之后，而 `rootView` 初始化即调用 `buildRootView()` 赋值 `toolbar`，依赖 Kotlin 省略 `= null` 初始化的编译优化 | 顺序脆弱（真机验证有效） | `toolbar` 声明前移至 `rootView` 之前 | 真机 `setTitle` / `h5Title` 标题更新正常 |
| F-4 | info | `window/BridgeWindow.kt` 返回键注释 | 注释仍写「可后退 → goBack」 | 文档漂移 | 改为 `history.back()` 口径 | — |

**critical 0 / warning 0 / info 4（全部已修复并复测）**。修复后：`assembleDebug` 无警告（原 `onBackPressed` deprecated 警告随 Dispatcher 迁移消失）、单测 46/46、真机 `setTitle` / `h5Title` / FAB 拖动 / 徽标复测通过（`assets/device/phase4-01~03-*.png`）。

## 4. 全局规范 §5 AI 代码人工确认清单（待人工逐项确认）

- [ ] 复杂业务逻辑：导航栏五级规则 / 返回键语义是否符合 PRD 流程 7 与 v2 §4.3 / §5.3-3
- [ ] 边界与异常：面板销毁、剪贴板失败、空标题、并发日志计数
- [ ] 安全：日志脱敏、`evaluateJavascript` 固定字符串、无新增桥暴露面
- [ ] 兜底冗余：F-1 / F-2 加固是否接受
- [ ] 副作用：是否误改需求范围外公共逻辑（核对结论：`bridge/BridgeConfig|BridgeParams|JsResult`、`location/*`、`loader.js` 零改动）

## 5. 人工干预记录

| 时间 | 轮次 | 要点 |
| --- | --- | --- |
| 2026-12-19 | Phase4 | 用户「do phase4」授权；审查规范无版本冲突；4 项 info 自修自测，无需人工裁决；§5 清单待人工 |