# JSD-003 PRD：容器页调试区弹层化（WebView 全屏 + Material 调试面板 + pushWindow 导航栏）

## 文档信息

- 状态：**v2 已评审通过**（unsop-create-prd 产物，grill-me 两轮门禁已通过；v2 增补 pushWindow 导航栏；评审后按 `e5f587e` 同步真机冒烟事实与 AC-1 测量口径）
- 负责人：JohnieXu（单角色：负责人 + 研发）
- 评审人：JohnieXu（个人 demo 仓，owner 自评）
- 创建 / 更新：2026-12-19
- 关联资料：
  - 前序需求：`../JSD-002/`（PRD / 开发方案 / `JSD-002-联调清单.md` / `JSD-002-冒烟执行报告.md`（`e5f587e`，真机 18 场景）/ assets）、`../JSD-001/`
  - 本仓规范：`AGENTS.md`（Stack Overlay：`primary=native` / `knowledge-adapter=local` / `runtime-smoke=none` / `design-source=spec` / `ui-mode=none`）、`docs/ARCHITECTURE.md`、`docs/BUILD.md`
  - 现状代码：`app/src/main/java/io/github/joniexu/jsbridgedemo/MainActivity.kt`、`window/{WindowStack,BridgeWindow}.kt`、`app/src/main/res/layout/activity_main.xml`、`app/build.gradle.kts`、`settings.gradle.kts`
  - 现状截图：`../JSD-002/assets/smoke-04-selftest-log.png`（顶部常驻调试区）
  - 契约（仓外，只引用）：h5-journey-monorepo `docs/requirements/1004666/电信APP能力接入方案-对外v2.md` §4.3（`title`）/ §5.3-1（导航栏形态待确认）/ §5.3-2（保留 query）/ §5.3-3（返回/关闭）；`thirdparty/高德用车JsBrdige技术文档.md`（pushWindow 导航栏标题、setTitle「自带导航栏只展示返回键和标题」）
  - 中旅 Flutter 体系参照（仓外）：h5-journey-monorepo `docs/domains/infrastructure/host-navbar-visibility-caliber.md`（OPEN_PAGE 按 `title` 生成原生头）、`packages/legacy-app/src/utils/webviewNavigation.js`（`/web?url=…&title=…`）、`shared/utils/src/utils/cashier.ts` + `docs/domains/pay/README.md`（`hideBar=1` 隐藏原生栏）、营销页 `h5Title=1` 透传

## 背景与现状证据

JSD-002 交付了双入口 WebView 容器（① 自测页 / ② 电信 H5 联调）。容器页 `MainActivity` 在 WebView 上方**常驻三块调试区**：URL 行（输入框 + 加载 / 入口 / 重载默认页）、定位档位行（Spinner + 授予定位于）、状态栏（最多 6 行日志）。WebView 容器按剩余空间布局，**不占满屏幕**。

**现状与证据（代码事实，2026-12-19）**：

- `activity_main.xml` 为垂直 `LinearLayout`，`windowContainer` 高度 `0dp + weight=1`；三块调试区合计约占屏幕上方 1/5。
- 基线：模拟器 `smoke-04` 截图估算 WebView 高度约占 Activity 可用区域 **78%**（非精确值）；真机精确基线用 CDP 读视口高度对比 `adb shell wm size` 补测（**MIUI 上 `uiautomator dump` 对本 app 返回 `null root node`，不可用**，见 `../JSD-002/JSD-002-冒烟执行报告.md` §5）。
- 工程现状：`android.app.Activity`（非 AppCompat）、framework 主题 `Theme.Material.Light.NoActionBar`、运行时零三方依赖；`settings.gradle.kts` 已配 `google()`，`android.useAndroidX=true`。
- 日志链路：`WindowStack` / `BridgeWindow` / `AmapJsBridge` 经 `onStatus` 回调进 `appendStatus`，**只更新 UI**；logcat（Tag `JSBridge`）由各处单独 `Log.d` 输出，与面板日志是两套、不同步。面板日志无时间戳、仅 6 行。
- `tools/cdp-eval.ps1` 经 CDP 驱动 WebView，不依赖原生控件，不受本需求影响。
- `JSD-002-联调清单.md` 含「容器地址栏输入 … → 加载」步骤，改造后需同步改写。

**导航栏现状与契约缺口（代码事实 + 契约核对）**：

- demo 所有窗口（根 + `pushWindow`）都是无导航栏的全屏 WebView；`WindowStack.push()` 把 `title` 写入 `activity.title`，但 Activity 为 `NoActionBar`，**写入不可见**；`setTitle` 桥只记一条日志。即 `title` / `setTitle` 在 demo 中**没有任何可见效果**。
- v2 §4.3：`title` 为「新 WebView 导航栏标题，未传时可取网页标题」，电信侧均需支持；§5.3-1：专区页面默认 H5 自绘导航栏，**电信 WebView 是否再展示原生导航栏待双方确认（避免双导航栏）**；§5.3-2 要求 WebView 保留 URL query。
- 高德文档：pushWindow「支持设置新的 webview 导航栏标题」；「自带导航栏只展示返回键和标题，不可有其他操作」。
- 中旅 Flutter 体系（我方 H5 已对接的参照）：原生导航头**由 `OPEN_PAGE` 的 `title` 参数生成**（有 → 有头，无 → 丢头，`webviewNavigation.js` 注释「title 必传，不传会丢失导航头」）；`hideBar=1` 隐藏原生栏（收银台主路径，H5 自绘）；`h5Title=1` 仅营销页透传，h5 侧不消费（语义由 Flutter 侧定义，本需求按用户口径采用，见 D12）。
- 我方 h5 侧：专区 H5 已接 `setH5NavBarSelfDrawn()` 自绘导航（双标记机制，默认自绘），**根窗口不得有原生导航栏**；风险表登记「电信原生导航栏形态未定（待澄清 #10）」。

## 目标用户与使用场景

| 用户 | 场景 | 价值 |
| --- | --- | --- |
| 我方 H5 研发 | 真机 / 模拟器上验证 H5 页面布局与桥能力 | WebView 可视区与电信 APP 真实宿主一致，减少布局误判 |
| 电信侧联调人员 | 参照 demo 验证自研容器 | 容器形态贴近真实 APP（无常驻调试条），调试能力按需唤出；`pushWindow` 导航栏（`title` / `hideBar` / `h5Title`）与返回键语义有可参照实现 |
| 联调人员（含本人） | 联调时看日志、切定位档位、补 URL 参数（如 `externalApp=fjdx`） | 调试能力一项不少，日志容量更大、可复制、有未读提示 |

## 问题陈述与价值

- 问题 1：调试区常驻挤占 WebView 约 1/5 高度，H5 侧按缩水后的可视区适配，进电信 APP 后布局有偏差；日志仅 6 行且无时间戳，排查时上下文丢失。
- 问题 2：`pushWindow` 新窗口没有导航栏，`title` / `setTitle` 无可见效果，新窗口除系统返回键外无可见返回入口；电信侧参照 demo 时看不到导航栏行为，且 v2 §5.3-1 的「原生栏形态」缺对照工具。
- 价值：WebView 占满可用区域，所见即真实宿主；调试面板信息容量与可操作性提升；`pushWindow` 导航栏按中旅同构的 query 规则可控，电信侧有参照、联调时有对照开关。
- 不处理的代价：H5 布局按 78% 高度适配，进电信 APP 需返工；联调期日志 6 行滚动丢关键上下文；导航栏形态只能口头约定，联调时再暴露。

## 目标、成功指标与非目标

### 目标

1. WebView 容器占满 Activity 可用区域（状态栏下 → 导航栏上）。
2. 调试能力（地址 / 定位 / 入口 / 日志）迁入 Material `BottomSheetDialog`，**功能一项不少**。
3. 日志面板扩容（200 行 + 时间戳）并具备清空 / 复制 / 未读提示，面板日志同步 logcat。
4. 两入口（① 自测 / ② 联调）行为一致。
5. `pushWindow` 窗口按中旅同构的 query 规则展示 / 隐藏原生导航栏（`title` / `hideBar=1` / `h5Title=1` 三档 + 无参无栏），返回键复用系统返回键语义，`setTitle` 实时更新标题。

### 成功指标

| 指标 | 基线 | 目标 | 测量窗口 / 口径 | 数据来源 |
| --- | --- | --- | --- | --- |
| WebView 高度占 Activity 可用区域比例 | 约 78%（估算；真机按本行口径补精确值） | **100%**（上沿 = 状态栏下沿，下沿 = 导航栏上沿，误差 0 px；有原生导航栏的窗口，WebView 占导航栏以下全部区域） | 真机 Redmi K30 + 模拟器各 1 次：CDP 读 `window.innerHeight` 对比 `adb shell wm size` 可用高度（MIUI `uiautomator dump` 对本 app 不可用）；模拟器另补 dump | `JSD-003/assets/device/` 截图 + 测量记录 |
| 打开调试面板所需点击次数 | 0（常驻），但常驻占高 | **≤ 1 次** | 人工操作 | 截图 |
| 面板日志可见容量 | 6 行 | **200 行**（环形缓冲） | 连续触发 >6 条日志后开面板滚动到底计数 | 截图 |
| 原调试功能在面板内可用项 | 加载 / 重载默认页 / 入口 / 定位档位 / 授予定位于 / 日志 | **6 / 6** | 逐项操作 | 截图 |
| `pushWindow` 导航栏四档行为 | 无栏（`title` 不可见） | **4 / 4**：`title` → 有栏标题=title；`hideBar=1` → 无栏；`h5Title=1` → 有栏标题=网页标题；无参 → 无栏 | 逐档触发 `pushWindow` 并截图 | 截图 |
| 自测页自动用例 | 12 / 12 | **12 / 12**（回归不退化） | 「一键跑全部自动用例」 | 截图 |

### 非目标

- 不改桥 12 方法契约、窗口栈语义（`pushWindow` / `popWindow` / `closeWhenLaunch`）、白名单、唤端拦截、注入机制。
- 不做沉浸式（WebView 不延伸到状态栏 / 导航栏之下）。
- 不做「隐藏调试入口」开关、不做 FAB 位置持久化。
- 不做日志分享、日志落文件、日志导出。
- 不引入 Compose；桥能力层不新增任何依赖。
- 不改根窗口「无原生导航栏」形态；不实现中旅 `OPEN_PAGE` 协议本身（只借鉴其 `title` / `hideBar` / `h5Title` 的 query 口径）。
- 不改 `pay-transit.html` 的 `<h1>`（原生栏 + H1 的视觉重复仅记录观察，见 R8）。

## 需求范围

### 本期范围

- `MainActivity` 容器页 UI 重构：WebView 全屏 + 悬浮入口 + `BottomSheetDialog` 调试面板（地址 / 定位 / 系统 / 日志）。
- 引入 AndroidX Material；两 Activity 迁 `AppCompatActivity` + Material3 日间 NoActionBar 主题。
- 日志：200 行环形缓冲、时间戳、自动滚底、清空、复制、FAB 未读徽标、同步 logcat。
- `pushWindow` 窗口原生导航栏：返回键 + 标题（Material TopAppBar 形态）；`title` / `hideBar=1` / `h5Title=1` 规则；`setTitle` 更新；调试面板「pushWindow 导航栏」总闸开关。
- 文档同步：`ARCHITECTURE.md` / `AGENTS.md`（依赖口径、目录职责、导航栏规则）/ `README` / `BUILD.md` / `JSD-002-联调清单.md` 操作步骤。
- 真机回归：JSD-002 真机冒烟已由 `e5f587e` 完成（18 场景：通过 16 / 预期负路径 1 / AC-9 ④ 为 h5 侧缺口），本期为容器 UI 改造后的回归——自测页 12/12、手动项 13~18、联调清单 4 项（④ 以桥层 `popWindow` 关窗为容器侧通过口径）。

### 非本期范围

- 上文非目标全部项。
- JSD-002 的 TBD-1（支付中转域名补白）、TBD-2（C 端 `window.open` / `externalApp` 核实）仍归 JSD-002，本需求只在真机回归时顺带记录观察结果。
- 电信侧是否支持 `hideBar` / `h5Title` query（双方约定事项，见 TBD-2）。

## 用户流程与关键规则

### 流程 1：进入容器 → WebView 全屏

入口页点 ① 或 ② → 容器页启动 → WebView 立即占满可用区域并加载入口默认 URL → 半透明 FAB 叠放在 WebView 右下（初始位置）。根窗口**无原生导航栏**。

### 流程 2：打开调试面板

点 FAB → `BottomSheetDialog` 从底部弹出（初始半屏，可上拉）→ 可见四个区块：**地址**（URL 输入框 + 加载 / 重载默认页 / 返回入口选择页）、**定位**（档位 Spinner + 授予定位于）、**系统**（清空日志 / 复制日志 / 「pushWindow 导航栏」开关）、**日志**（滚动列表，自动到底）。

- 返回键 / 下滑遮罩 → 关面板，**不触发 WebView 后退**。
- 面板打开期间 Activity 因根窗口关闭而 `finish()` → 面板随 Activity 销毁，不得泄漏 window（崩溃即缺陷）。

### 流程 3：地址区块规则

- 打开面板时 URL 框**预填当前顶层窗口 URL**（而非入口默认 URL），便于在当前地址上补参数。
- 「加载」：空地址 → 面板保留 + 日志「请输入地址」；白名单不通过 → 面板保留 + 日志「⛔ 地址不在白名单，未加载」；通过 → **关面板**并重置根窗口加载该地址。
- 「重载默认页」→ 关面板，按入口默认 URL 重置根窗口。
- 「返回入口选择页」→ 关面板，`finish()` 回入口页。

### 流程 4：定位区块规则

- 档位 Spinner 选择即生效（释放旧 provider、新建；与现状一致），日志「切换定位档位：…」。
- 「授予定位于」→ 系统权限弹窗（显示在面板之上）→ 结果写日志「定位权限已授予 / 被拒绝」。

### 流程 5：日志规则

- 面板关闭时新日志到达 → FAB 显示未读圆点；打开面板即清除；面板打开期间到达的日志实时追加并滚到底，不计未读。
- 超过 200 行 → 丢弃最旧。
- 「清空日志」→ 列表清空（demo 不加二次确认）。
- 「复制日志」→ 缓冲全部内容写系统剪贴板 → Toast「已复制 N 行」；剪贴板不可用 → Toast 失败提示，不崩溃。
- 每条面板日志同步写 logcat（Tag `JSBridge`）。

### 流程 6：FAB 规则

- 可拖动，松手吸附左 / 右边；垂直位置限制在 WebView 区域内（不压状态栏、不被导航栏裁切）。
- 位置不做持久化（每次启动回初始位置）。

### 流程 7：`pushWindow` 窗口导航栏规则（优先级从高到低）

| 优先级 | 条件 | 结果 |
| --- | --- | --- |
| ① | 面板「pushWindow 导航栏」总闸 = 关 | **不展示**（覆盖一切；联调对照电信无栏形态） |
| ② | `pushWindow.url` query 带 `hideBar=1` | **不展示**（收银台 / 自绘导航页主路径，同中旅口径） |
| ③ | `pushWindow.title` 非空 | **展示**，标题 = `title`（中旅 `OPEN_PAGE` 同构主路径） |
| ④ | `pushWindow.url` query 带 `h5Title=1` | **展示**，标题取网页标题（`document.title`；对应 v2 §4.3「未传时可取网页标题」） |
| ⑤ | 其余（无 `title`、无 query） | **不展示**（中旅「不传 title 丢失导航头」同构） |

**参数组合冲突处理**（`title` 入参 vs URL query；显式优先级消解，不静默取其一）：

| 组合 | 结果 | 理由 |
| --- | --- | --- |
| `title` + `hideBar=1` | 无栏；`title` 仅记日志、不显示 | 页面自绘导航时原生栏无处显示标题——URL 自描述（页面最懂自己）优先于调用方参数（AC-21） |
| `title` + `h5Title=1` | 有栏，标题 = `title` | 同为标题来源，显式入参优先于隐式「取网页标题」；`h5Title=1` 被忽略（中旅侧优先级未知，联调核对，见 TBD-2） |
| `hideBar=1` + `h5Title=1` | 无栏 | `hideBar` 覆盖一切 |
| 三者皆无 | 无栏 | 中旅「不传 title 丢失导航头」同构 |

- 根窗口永远不走本规则，**永不展示**原生导航栏。
- 导航栏只含**返回键 + 标题**，不放其他操作（高德口径）。
- 导航栏返回键：**复用系统返回键语义**——页面可后退 → 后退；不可后退 → 关闭当前窗口（与 v2 §5.3-3「可后退则后退、不可后退则关闭」一致）。
- `setTitle` 桥：更新**当前顶层窗口**导航栏标题；顶层窗口无栏时仅记日志（不凭空造栏）。
- 开关只影响**之后新开**的窗口，已开窗口不变。

### 流程 8：面板「pushWindow 导航栏」开关

- 默认**开**；关 → 之后 `pushWindow` 新窗一律无栏；开 → 恢复流程 7 规则。
- 开关状态仅存于当前容器会话（Activity 内），不做持久化。

## 需求清单

优先级口径：**Must** = 不满足则本需求不成立或原功能退化；**Should** = 明确期望，可在评审中降级；无 Could。

| ID | 描述 | 优先级 | 前置条件 | 正常行为 | 异常 / 边界行为 |
| --- | --- | --- | --- | --- | --- |
| REQ-001 | WebView 容器占满 Activity 可用区域，无常驻调试区 | Must | 无 | 启动即全屏加载 | 无 |
| REQ-002 | Material `BottomSheetDialog` 调试面板，承载地址 / 定位 / 系统 / 日志四区块 | Must | REQ-001 | 点 FAB 打开；返回键 / 遮罩关闭且不影响 WebView | 面板打开时 Activity 销毁不泄漏 |
| REQ-003 | 可拖动、松手贴边的半透明 FAB 作面板入口；两入口一致 | Should | REQ-002 | 拖动、贴边、不超出 WebView 区域 | 位置不持久化 |
| REQ-004 | 地址区块：URL 框预填当前顶层 URL；加载（白名单校验）；重载默认页；返回入口选择页 | Must | REQ-002 | 通过 → 关面板并加载；重载 → 关面板；返回入口 → `finish()` | 空地址 / 白名单不通过 → 面板保留 + 日志提示 |
| REQ-005 | 定位区块：档位 Spinner（选择即生效）+ 授予定位于 | Must | REQ-002 | 与现状行为一致，结果写日志 | 拒绝授权 → 日志提示，定位按失败回调 |
| REQ-006 | 日志核心：200 行环形缓冲、自动滚底、`HH:mm:ss` 时间戳、清空 | Must | REQ-002 | 新日志实时追加 | 超限丢最旧 |
| REQ-007 | 日志增强：复制到剪贴板；FAB 未读圆点徽标；面板日志同步 logcat | Should | REQ-006 | 复制 → Toast 行数；关闭时新日志 → 徽标；打开即清除 | 剪贴板失败 → Toast，不崩 |
| REQ-008 | 引入 AndroidX Material；两 Activity 迁 `AppCompatActivity` + Material3 日间 NoActionBar；桥能力层零新增依赖 | Must | 无 | 两页主题一致；`JSBridgeKeys` 仍为 12 项 | 无 |
| REQ-009 | 文档同步：`ARCHITECTURE.md` / `AGENTS.md` / `README` / `BUILD.md` / `JSD-002-联调清单.md` 操作步骤 | Must | REQ-004 | 文档与代码一致 | — |
| REQ-010 | 真机回归（JSD-002 冒烟已由 `e5f587e` 完成，本期为改 UI 后的回归）：自测页自动 12/12、单测、`assembleDebug`、手动项 13~18、联调清单 4 项 | Must | REQ-001~009 | 证据落 `JSD-003/assets/device/`，回写 JSD-002 联调清单本轮结果 | 地图项按预期负路径（真机无地图应用）；联调 ④ 按 h5 侧缺口口径（桥层 `popWindow` 关窗即容器侧通过）；其余外部依赖如实记录 |
| REQ-011 | `pushWindow` 窗口原生导航栏（返回键 + 标题）：按 `title` / `hideBar=1` / `h5Title=1` / 无参四档规则显隐；返回键复用系统返回键语义；`setTitle` 更新顶层标题；根窗口永不展示 | Must | REQ-001 / REQ-008 | 四档行为符合流程 7；导航栏下方为 WebView | 页面标题为空时标题显示空白，不崩溃 |
| REQ-012 | 调试面板「pushWindow 导航栏」总闸开关：默认开，关 = 之后新窗一律无栏；会话内有效 | Should | REQ-002 / REQ-011 | 切换后仅影响之后新开窗口 | 不持久化 |

## 非功能与兼容/迁移要求

- **兼容**：`minSdk 24` 不变；所选 Material 版本须同时支持 `minSdk 24` 与 `compileSdk 36`（版本在 Phase2 核定）；验证设备为 Redmi K30（Android 12）+ 模拟器 API 36。
- **性能**：面板打开 ≤ 300ms（主观流畅即可，不作硬门禁）；FAB 不阻塞 WebView 滚动与点击（FAB 自身区域除外）；导航栏显隐不引起 WebView 重建或页面重载。
- **体积**：APK 预期增大约 2~3MB（demo 非生产，可接受）。
- **安全**：凭据不入库；日志脱敏沿用现状（号码只记存在、剪贴板只记长度、支付参数不落日志、`headers` 只记 key 与 `Referer`）；复制日志不绕过脱敏（缓冲内容本身已脱敏）。
- **迁移**：`android.app.Activity` → `AppCompatActivity`；`onBackPressed` 覆写与 `requestPermissions` 行为保持；状态栏 / 导航栏外观不回退。
- **契约兼容**：`hideBar` / `h5Title` 为 URL query 约定，不改 v2 `pushWindow` 入参结构；v2 §5.3-2 要求 WebView 保留 query，故不违约；query 参数原样透传给页面，demo 不剥离。
- **回退**：revert 对应提交即可，无数据迁移。

## 验收标准

| ID | 关联 | 条件 / 操作 | 可观测结果 | 测量口径 |
| --- | --- | --- | --- | --- |
| AC-1 | REQ-001 | 真机启动入口 ①；CDP 读 `window.innerHeight` / `getBoundingClientRect` 对比 `adb shell wm size` 可用高度（MIUI `uiautomator dump` 不可用）；模拟器补 dump | 根窗口 WebView 上沿 = 状态栏下沿、下沿 = 导航栏上沿，高度 = 可用区域 100% | 测量记录 + 截图 `device/01-fullscreen.png`（模拟器另附 dump） |
| AC-2 | REQ-002 / 003 | 点 FAB | `BottomSheet` 弹出，地址 / 定位 / 系统 / 日志四区块可见 | 截图 |
| AC-3 | REQ-003 | 拖 FAB 至左侧松手 | 吸附左边；不超出 WebView 区域 | 截图 |
| AC-4 | REQ-004 | 打开面板 | URL 框文本 = 当前顶层窗口 URL | 人工核对 / dump |
| AC-5 | REQ-004 | 输入白名单地址 → 加载 | 面板关闭，页面加载，日志「加载中 / 已加载」 | 日志 + 截图 |
| AC-6 | REQ-004 | 输入 `https://example.com` → 加载 | 面板保留，日志「⛔ 地址不在白名单，未加载」 | 截图 |
| AC-7 | REQ-004 | 重载默认页 / 返回入口选择页 | 分别：回到入口默认 URL / `finish()` 回入口页 | 截图 |
| AC-8 | REQ-005 | 切档位 → 授予定位于 | 日志「切换定位档位」；系统权限弹窗；结果写日志 | 截图 |
| AC-9 | REQ-006 | 触发 > 6 条日志后开面板 | 全部可见（≤ 200）、每行带时间戳、滚到底 | 截图 |
| AC-10 | REQ-006 | 清空日志 | 列表为空 | 截图 |
| AC-11 | REQ-007 | 复制日志 → 粘贴到任意输入框 | 文本 = 缓冲内容；Toast「已复制 N 行」 | 人工 |
| AC-12 | REQ-007 | 面板关闭时产生新日志 | FAB 出现未读圆点；打开面板后消失 | 截图 |
| AC-13 | REQ-007 | 任意操作后 `adb logcat -d -s JSBridge` | 面板日志同步出现在 logcat | `device/logcat-jsbridge.txt` |
| AC-14 | REQ-002 | 面板打开时按返回键 | 面板关闭，WebView 不后退 | 截图 / 日志 |
| AC-15 | REQ-008 | 构建通过；入口页 / 容器页外观 | Material3 主题一致；`JSBridgeKeys` 仍 12 项（自测页 01） | 构建输出 + 截图 |
| AC-16 | REQ-010 | 自测页「一键跑全部自动用例」 | 12 / 12 PASS（含 12 开中转页） | 截图 |
| AC-17 | REQ-010 | `:app:testDebugUnitTest` + `:app:assembleDebug` | 全部通过 | 命令输出 |
| AC-18 | REQ-010 | 真机手动项 13~18 + JSD-002 联调清单 4 项 | 13 / 14 / 16 通过；15 地图按预期负路径（真机无地图应用）；17 根窗口 `popWindow` 回入口页；联调 ①②③ 通过，④ 以桥层 `popWindow` 关窗回入口页为容器侧通过（h5 侧缺口不变）；其余外部依赖如实记录 | 截图 + 回写清单 |
| AC-19 | REQ-009 | 文档核对 | 五处文档与代码一致（含导航栏规则） | 人工核对清单 |
| AC-20 | REQ-011 | 自测页 12 用例（`pushWindow` 传 `title`）或经 CDP 调 `pushWindow({ url, title: '收银台' })` | 新窗口顶部展示原生导航栏，标题 = 传入 `title`；仅返回键 + 标题；WebView 占导航栏以下全部区域 | 截图 + dump |
| AC-21 | REQ-011 | 经 CDP 调 `pushWindow({ url: 'https://demo.local/pay-transit.html?hideBar=1', title: 'X' })` | 新窗口无导航栏（`hideBar=1` 覆盖 `title`）；页面 query 原样保留 | 截图 |
| AC-22 | REQ-011 | 经 CDP 调 `pushWindow({ url: 'https://demo.local/pay-transit.html?h5Title=1' })`（不传 `title`） | 新窗口有导航栏，标题 = 网页标题（如「支付中转页（模拟）」） | 截图 |
| AC-23 | REQ-011 | 经 CDP 调 `pushWindow({ url: 'https://demo.local/pay-transit.html' })`（不传 `title`、无 query） | 新窗口无导航栏 | 截图 |
| AC-24 | REQ-011 | 有栏窗口：页内先产生历史 → 点导航栏返回键；再在无历史窗口点返回键 | 前者页面后退；后者关闭当前窗口回上层 | 截图 / 日志 |
| AC-25 | REQ-011 | 有栏窗口调 `setTitle({ title: '新标题' })`；无栏窗口调 `setTitle` | 前者导航栏标题实时更新；后者仅记日志、不造栏 | 截图 + 日志 |
| AC-26 | REQ-012 | 面板关「pushWindow 导航栏」→ 开带 `title` 新窗；再开开关 → 再开新窗 | 关：新窗无栏；开：新窗有栏；已开窗口不变 | 截图 |

## 发布条件、可观测性与回退要求

- **发布条件**：AC-1 ~ AC-26 通过（AC-18 中受 C 端外部依赖影响的项目允许如实标记为「外部依赖未满足」，不视为本需求缺陷）；提交仅含 `jsbridge-android-demo/` 文件；Conventional Commits，scope `jsbridge`。
- **发布方式**：个人 demo 集合仓默认分支 `next` 直接提交，无灰度流程。
- **可观测性**：调试面板日志 + logcat（Tag `JSBridge`）+ `JSD-003/assets/device/` 截图与 dump。
- **回退**：revert 对应提交（demo 无数据迁移）。

## 依赖、风险与待决事项

### 依赖

- AndroidX Material 稳定版（`google()` 仓库；首次构建需联网拉取）。
- JSD-002 联调清单（回归项）；C 端联调账号由人工输入（不入库）。
- `hideBar` / `h5Title` 口径来源：中旅 Flutter 体系（h5 仓用法）+ 用户口径（D12）。

### 风险

| # | 风险 | 影响 | 缓解 |
| --- | --- | --- | --- |
| R1 | Material 版本与 `compileSdk 36` / AGP 8.13.1 / `minSdk 24` 兼容性 | 构建失败 | Phase2 核定版本，选稳定版；构建门禁 AC-17 |
| R2 | AppCompat 迁移改变 `onBackPressed` / 主题行为 | 返回键语义、状态栏外观偏差 | AC-14 / AC-24 + 真机截图对比 |
| R3 | FAB 遮挡 H5 自带浮动按钮（如客服入口） | 联调误触 | 可拖动贴边；联调时核实并记录 |
| R4 | 面板内软键盘顶起布局 | URL 输入体验 | Phase2 处理（`adjustResize` + 面板可滚动）；AC-5 验证 |
| R5 | 联调清单依赖 C 端：账号人工输入；C 端磁贴为同 WebView 导航（JSD-002 R-01 已关闭）；C 端**未拼接** `externalApp=fjdx`（H5 经桥握手降级仍挂载，JSD-002 R-02 已核实）；H5 首页返回为 h5 侧缺口（JSD-002 AC-9 ④） | AC-18 ④ 页面级返回不可控 | ④ 以桥层 `popWindow` 关窗为容器侧通过口径；h5 侧缺口已转交 h5 仓，不阻塞本期 |
| R6 | 电信侧不识别 `hideBar` / `h5Title` query | H5 传了参数但电信容器仍按自有形态渲染 | 记为 TBD-2；H5 侧可用 `title` 入参兜底（有栏）；联调时以 AC-21/22 的 demo 行为作为对照说明 |
| R7 | 网页标题在页面加载完成前为空 / 过长 | `h5Title=1` 窗口标题短暂空白或截断 | 标题空白时显示空、不崩溃；过长由导航栏自身省略（Phase2 核） |
| R8 | 原生导航栏 + 中转页 `<h1>` 视觉重复 | 观感重复，不影响功能 | 本需求不改页面（非目标）；联调时观察，若需调整归 h5 仓 / 后续需求 |

### 待决事项（非阻塞）

| # | 事项 | 负责人 | 最迟决策点 | 逾期影响 |
| --- | --- | --- | --- | --- |
| TBD-1 | Material 具体版本号 | JohnieXu（Phase2 核定） | Phase2 方案评审 | 不阻塞 PRD；仅影响构建脚本 |
| TBD-2 | 电信侧是否支持 `hideBar` / `h5Title` query（及 v2 §5.3-1 原生栏形态最终口径） | JohnieXu（与电信确认） | 电信容器联调前 | 不阻塞 demo；若电信不支持，H5 侧改用 `title` 入参兜底，demo 规则仍为参照实现 |

## 决策记录

| # | 决策 | 结论 | 确认 |
| --- | --- | --- | --- |
| D1 | 需求号 | JSD-003 | 用户，2026-12-19 |
| D2 | 面板承载形态 | Material `BottomSheetDialog` 半屏底部弹层 | 用户，2026-12-19 |
| D3 | 依赖策略 | 引入 AndroidX Material；两 Activity 迁 AppCompat + Material3 日间 NoActionBar；桥层零新增依赖 | 用户，2026-12-19 |
| D4 | 面板入口 | 可拖动、松手贴边的半透明 FAB；位置不持久化 | 用户，2026-12-19 |
| D5 | 联调入口 | 两入口都保留调试入口，行为一致 | 用户，2026-12-19 |
| D6 | 日志面板 | 200 行环形 + 时间戳 + 清空 / 复制 + 未读徽标 + 同步 logcat | 用户，2026-12-19 |
| D7 | 验收口径 | WebView 占满 + ≤1 次点击开面板 + 原功能 6/6 + 回归 12/12 + 真机回归（原含 JSD-002 欠账；该欠账已由 `e5f587e` 还清，本期改为改 UI 后的回归，口径见 REQ-010 / AC-18） | 用户，2026-12-19（口径随 `e5f587e` 事实同步） |
| D8 | 优先级口径 | Must：REQ-001/002/004/005/006/008/009/010/011；Should：REQ-003、REQ-007、REQ-012 | 用户，2026-12-19（随 PRD 评审可调） |
| D9 | 导航栏是否纳入本期 | 纳入 JSD-003（REQ-011 / 012），不另立需求 | 用户，2026-12-19 |
| D10 | 导航栏默认形态 | 根窗口无栏、`pushWindow` 窗口有栏；实现参考中旅 Flutter 体系，**通过 URL query 控制** | 用户，2026-12-19 |
| D11 | 导航栏返回键语义 | 复用系统返回键（可后退 → 后退；否则关闭当前窗口） | 用户，2026-12-19 |
| D12 | 标题与显隐规则 | `hideBar=1` → 无栏；`title` 非空 → 有栏标题=title；`h5Title=1` → 有栏标题取网页标题；无参 → 无栏；`setTitle` 更新顶层标题 | 用户，2026-12-19（Q6 无栏 + Q7 `h5Title` 语义按推荐） |
| D13 | 面板总闸开关 | 加「pushWindow 导航栏」开关，默认开，仅影响之后新开窗口 | 用户，2026-12-19 |

## 证据与来源

- knowledge adapter：`local`（直接读取本仓 `docs/` 与代码；无外部知识库）。
- 代码事实：`MainActivity.kt`（`appendStatus` 最多 6 行、UI 与 logcat 不同步）、`window/WindowStack.kt`（`title` 写 `activity.title` 不可见）、`window/BridgeWindow.kt`（WebView 全屏叠放、无导航栏）、`activity_main.xml`（三块常驻 + `weight=1`）、`AndroidManifest.xml`（`Theme.Material.Light.NoActionBar`、`adjustResize`）、`app/build.gradle.kts`（零运行时依赖）、`settings.gradle.kts`（`google()` + `useAndroidX`）。
- 截图基线：`../JSD-002/assets/smoke-04-selftest-log.png`。
- 契约（仓外）：v2 §4.3 / §5.3-1 / §5.3-2 / §5.3-3；高德文档 pushWindow / setTitle。
- 中旅体系（仓外）：`host-navbar-visibility-caliber.md` §1~§2（OPEN_PAGE 按 `title` 生成原生头；SPA `router.push` 无头）、`webviewNavigation.js:150-153`（`name='/web?url=…'` + `if (title) name += '&title=…'`）、`shared/utils/src/utils/cashier.ts:59` + `docs/domains/pay/README.md:132`（`hideBar=1` 隐藏原生栏，H5 自绘）、营销页 `h5Title=1` 透传（h5 侧无消费逻辑）。
- 前序：`../JSD-002/PRD.md`、`../JSD-002/JSD-002-联调清单.md`、`docs/HANDOFF.md` §〇。
- 工具事实：`tools/cdp-eval.ps1` 仅依赖 CDP。

## 评审确认

- grill-me 门禁第 1 轮：7 题（需求号 / 承载形态 / 依赖策略 / 入口形态 / 联调入口 / 日志规格 / 验收口径），用户「按推荐」→ frontier 重算无新决策点 → 用户「已达到共同理解」（2026-12-19）。
- PRD v1 评审中用户提出盲点「`pushWindow` 新 WebView 是否有导航栏」→ 补充轮：Q1~Q5 用户「其他按推荐」，Q2 批注补充「参考中旅 Flutter 体系通过 query 控制」；Q6（无 `title` 默认无栏）用户「ok」；Q7（`h5Title=1` = 显示原生栏、标题取网页标题）用户「按推荐」→ 补充 frontier 清空。
- D1 ~ D13 均为用户确认结论，非模型假设；`h5Title` 语义在 h5 仓只能证实「被透传」，最终按用户口径 D12 采用。
- 本 PRD 新增的交互细则（加载通过自动关面板、URL 框预填当前 URL、徽标规则、FAB 贴边规则、复制 Toast 文案、导航栏优先级表、开关会话内有效）为草稿细化，**随本 PRD 一并评审**。
- 事实同步（2026-12-19，PRD v2 评审通过后）：仓库新增提交 `e5f587e`（JSD-002 真机冒烟与联调清单执行，18 场景），原「JSD-002 真机冒烟欠账」已还清；本 PRD 的 REQ-010 / AC-1 / AC-18 / D7 / R5 已按该事实同步（AC-1 测量口径改为 CDP + `wm size`，因 MIUI `uiautomator dump` 对本 app 不可用）。该同步不改变需求范围与验收目标。
- PRD 状态：**v2 已评审通过，已进入研发流程**（Phase1 已启动）。