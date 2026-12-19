# JSD-002 PRD：JSBridge Demo 双入口改造（电信 H5 联调入口 + v2 能力集升级）

## 文档信息

- 状态：草稿，**待人工评审**（unsop-create-prd 产物，grill-me 门禁已通过）
- 负责人：JohnieXu（单角色：负责人 + 研发）
- 评审人：JohnieXu（个人 demo 仓，owner 自评）
- 创建 / 更新：2026-12-19
- 关联资料：
  - 契约真源（仓外，只引用不复制）：h5-journey-monorepo `docs/requirements/1004666/电信APP能力接入方案-对外v2.md`（v2，本次基准）、`电信APP能力接入方案-对外v1.md`（v1，扩展方法契约）、`thirdparty/高德用车JsBrdige技术文档.md`
  - 联调入口：h5-journey-monorepo `docs/requirements/1004666/local/联调入口.md`
  - 前序需求：`../JSD-001/`（PRD / 开发方案 / 不支持能力清单 / 冒烟证据）
  - 本仓规范：`AGENTS.md`（Stack Overlay：`primary=native` / `knowledge-adapter=local` / `runtime-smoke=none` / `design-source=spec` / `ui-mode=none`）、`docs/ARCHITECTURE.md`
  - 唤端拦截契约分析：`docs/domains/宿主容器与安全/唤端拦截-interceptUrls.md`

## 背景与现状证据

福建电信 APP 将以 WebView 承载我方疗休养专区 H5，并注入 `window.JSBridge`（协议形态对齐高德打车契约）。电信实现就绪前，JSD-001 交付了 Android 联调 Demo（单入口、6 方法）。契约随后演进到 v2：方法集收敛为 4 项必须（拨号 / 定位 / `pushWindow` / `popWindow`），支付改为微信 / 支付宝 **H5 支付**——经 `pushWindow` 新开中转页、scheme 唤端、`popWindow` 关窗，不再走 v1 的 `pay`。

**现状与证据（代码事实）**：

- 现有 Demo 方法集 6 项（`getCurrentLocation` / `getSystemInfo` / `makePhoneCall` / `setClipboard` / `setTitle` / `popWindow`）；回调字段为 `errorMsg`（v1 / v2 均为 `errorMessage`）；定位回调无 `city` / `code` / `coordType`；`popWindow` 直接 `finish()`；无 `pushWindow`（`不支持能力清单.md` 列为不支持）。
- 单入口只能加载内置自测页或手工输入 ts-h5 根地址，没有 C 端「疗休养（中旅）→ 去办理 → 我方 entry」的真实链路入口。
- ts-h5 测试环境已部署 external 桥适配层（实测主 bundle 含 `loadJSBridge` / `JSBridgeKeys` / `externalApp`），但仍是 v1 形态（含 `pay`，无 `pushWindow`）。
- 基线：JSD-001 内置自测页 SMOKE-01~11（模拟器 `Medium_Phone_API_36.1` 自动用例 + 真机 Redmi K30 15 场景）全部通过。

## 目标用户与使用场景

| 用户 | 场景 | 价值 |
| --- | --- | --- |
| 我方 H5 研发 | 在电信 APP 就绪前，经真实 C 端链路进入我方 H5，验证桥挂载、能力探测、定位 / 拨号 / 关窗 | H5 侧适配可先行验证，不阻塞等待电信包 |
| 我方 H5 研发（支付） | 用支付中转模拟页验证 `pushWindow` 开窗、`headers` 透传、scheme 唤端拦截、`closeWhenLaunch` 自动关窗、`popWindow` 窗口栈语义 | 支付窗口语义在宿主侧先跑通，待 H5 落地 v2 后直接复用 |
| 电信侧联调人员 | 参照 demo 的 12 方法契约与实现验证自研容器 | 一次看清 v2 四项 + 扩展方法的入参 / 回调 / 异常 |

## 问题陈述与价值

- 问题：Demo 与 v2 契约不一致且无真实联调入口，H5 侧桥适配与支付窗口语义没有宿主可验。
- 价值：缩短「电信就绪 → 联调」的前置时间；支付窗口语义（开窗 / 唤端 / 自动关窗 / 直接关窗）在 demo 内先验证，降低联调期返工。
- 不处理的代价：H5 侧只能等电信测试包；窗口语义靠口头约定，联调时再暴露。

## 目标、成功指标与非目标

### 目标

1. 双入口：能力自测 + 电信 H5 联调（线上测试环境真实链路）。
2. 桥方法集对齐 v2 四项（命名 / 入参 / 回调 / 窗口语义）并按 v1 补齐八项扩展，共 12 项。
3. 多窗口栈 + 唤端拦截，支撑 H5 支付的 `pushWindow` / `popWindow` / `closeWhenLaunch`。

### 成功指标

| 指标 | 基线 | 目标 | 测量窗口 / 数据来源 |
| --- | --- | --- | --- |
| 自测页可调方法数 | 6 | 12 | 编译后自测页能力探测；模拟器 + 真机各一轮 |
| 契约命名一致性 | 不一致（`errorMsg`） | 一致（`errorMessage`） | 自测页回调断言 + 单测 |
| 支付窗口语义用例 | 0 | 开窗回调 / headers / 唤端拦截 / `[]` 不拦截 / 自动关窗 / `popWindow` 栈 全部通过 | 自测页 + 中转模拟页；模拟器（未装微信）+ 真机 |
| 联调清单通过项 | 无入口 | 4/4 人工通过并留证 | `JSD-002/assets/` |

### 非本期范围

- iOS；生产混淆 / 加固 / 发布；高德定位 SDK 接入。
- 本地 entry 覆盖（拦截测试环境跳转改本地）——用户决策不做。
- v1 支付能力 `pay`、高德 `tradePay`。
- h5-journey-monorepo 任何改动（含 external 桥 v2 `pushWindow` 适配）。
- 支付全路径（真实微信 / 支付宝支付）联调——依赖 H5 侧落地 v2。

## 需求范围

### 本期范围

- 双入口与容器：入口选择页；两入口共用容器配置（能力集 / 白名单 / 定位档位）；C 端登录页为 http（demo 限定明文放行）。
- 桥能力：REQ-002（v2 四项）、REQ-003（v1 八项）、REQ-004（多窗口栈与唤端拦截）、REQ-005（未实现 / 参数错误 / 超时语义）。
- 容器安全：REQ-006 白名单。
- 验证页：REQ-007 自测页 + 支付中转模拟页 + 参考页。
- 文档：REQ-008。

### 非本期范围

见「非目标」。

## 用户流程与关键规则

### 流程 A：能力自测

入口选择页 → ① 能力自测 → 内置自测页 → 页面侧调用 `loadJSBridge(main)` 挂载 → 能力探测 / 逐项调用 / 一键自动用例 → 结果展示。`popWindow` 关闭容器回入口选择页。

### 流程 B：电信 H5 联调

入口选择页 → ② 联调 → C 端登录页（账号密码不入库，人工输入）→ 点「疗休养（中旅）」的「去办理」→ 自动跳转我方 entry（线上测试环境）→ 容器每次页面加载注入 loader.js → H5 页面侧 `loadJSBridge(main)` 挂载 → 桥能力可用；首屏返回经 `popWindow` 关闭 WebView 回入口选择页。

### 流程 C：支付窗口语义（模拟）

自测页 → `pushWindow({ url: 中转页, headers, interceptUrls, closeWhenLaunch })` → 新窗口加载中转页（首次请求携带 headers）→ 中转页触发 `weixin://` / `alipays://` → 命中前缀：取消加载 + 唤端 → 成功且 `closeWhenLaunch=true` 自动关窗 / 失败提示保留；`interceptUrls:[]` 不拦截；`popWindow` 关闭本窗。

### 关键规则

1. 回调必达且只达一次；统一 `{ code, errorMessage }`；`code`：`0` 成功 / `-1` 通用失败（含超时、未实现）/ `-2` 用户取消或拒绝授权 / `-3` 参数错误。
2. 未实现方法不得出现在 `JSBridgeKeys`；被调用回 `{ code:-1, errorMessage:'method not implemented' }`。
3. 定位：GCJ-02 浮点度数 ≤6 位小数（上限非定长，禁止 ×10⁶）；`coordType:'gcj02'`；`city` 本次固定 `''`；4s 内必回（原生 3.5s + JS 兜底 4.5s）。
4. `pushWindow` 开窗即回调，不代表支付结果；`url` 原样透传不改写；`headers` 仅首次加载附加；`interceptUrls` 默认 `["alipay","weixin","sms","tel"]`，数组原样，`[]` 不拦截；`closeWhenLaunch` 默认 `false`。
5. `popWindow` 直接关闭发起调用的 WebView，不用 `goBack()` 代替；根窗口调用关闭容器。
6. 唤端拦截：前缀匹配先于白名单；按窗口独立配置；根窗口挂默认前缀（`tel:` 等容器级放行）；异步唤端 / 关窗；失败提示并保留窗口。
7. 白名单只管主框架页面加载，不管 XHR。

## 需求清单

> 优先级口径：Must = v2 标注「必须」的能力 + 支撑双入口 / 窗口语义的容器行为；Should = v1 标注「可选」的扩展能力（本期全部实现，但裁剪时不影响主链路）。

| ID | 需求 | 优先级 | 前置条件 | 正常行为 | 异常行为 |
| --- | --- | --- | --- | --- | --- |
| REQ-001 | 双入口 | Must | 无 | 启动进入入口选择页；① 自测 → 内置自测页；② 联调 → C 端登录页；容器内可返回入口选择页 | 账号密码不入库，说明卡提示查阅联调入口文档；C 端页为 http，demo 开启明文加载 |
| REQ-002 | v2 四项能力：`makePhoneCall` / `getCurrentLocation` / `pushWindow` / `popWindow` | Must | loader 注入 + 页面侧挂载 | 契约逐字按 v2 §4.1–4.4：拨号填号不直拨；定位形态见规则 3；`pushWindow` 见规则 4；`popWindow` 见规则 5 | 缺号码 → `-3`；定位失败 / 拒绝 / 超时 → `error:'1'` + `code`；`url` 非法 / `interceptUrls` 非数组 → `-3` 不开窗；开窗失败 `-1` |
| REQ-003 | v1 八项扩展：`setClipboard` / `hideKeyboard` / `openMapNavigation` / `getSystemInfo` / `getAppName` / `setTitle` / `openShare` / `getAuthData` | Should | 同上 | 契约逐字按 v1 §4.3 / 4.4 / 4.5 / 4.7 / 4.8 / 4.10.1 / 4.10.4 / 4.10.6；`getAppName` 回 `fjdx`；`getAuthData` / `openShare` 为 demo 级实现 | 缺参数 → `-3`；无地图应用 / 分享失败 → `-1`；「无需回调」方法在传入 callback 时仍回调一次 |
| REQ-004 | 多窗口栈与唤端拦截 | Must | REQ-002 | 同容器内窗口栈；每窗口独立桥实例与拦截配置；返回键 canGoBack → 栈 → 关闭 | 未安装目标 APP → Toast 且窗口保留；同一窗口自动关窗只一次，不误关上层；未命中的非 http(s) scheme 拦截记日志 |
| REQ-005 | 未实现 / 参数错误 / 超时语义 | Must | 无 | `pay` / `tradePay` / 未知 → `method not implemented`；非法参数 `-3`；超时 `-1`（定位沿用 `error:'1'` 形态） | 回调只达一次；桥不可用 → `{ code:-1, errorMessage:'native bridge unavailable' }` |
| REQ-006 | 域名白名单 | Must | 无 | 放行我方 H5 页面域名（test / pre / pro）与 callcenter 域名、C 端联调 IP `101.132.149.149`、高德打车 / 地图域名、内置 assets；DEBUG 另放行 `es.amap.com` | 非白名单主框架 http(s) 跳转拦截并记录；支付中转域名未知时按 TBD-1 手工补白 |
| REQ-007 | 自测页 + 支付中转模拟页 + 参考页 | Must | REQ-002~005 | 能力探测期望 12 项；一键自动用例 + 手动项；中转页四动作（唤微信 / 唤支付宝 / 普通跳转 / `popWindow`） | 未检测到 loader 注入 8s 内提示失败 |
| REQ-008 | 文档同步 | Must | 代码落地 | `AGENTS.md` 契约段 / 白名单 / 目录结构、`ARCHITECTURE.md`、`README.md` / `HANDOFF.md`、`不支持能力清单.md`（JSD-002 版）、domains 叶子文档补代码入口 | 文档与代码不一致视为未完成 |

## 非功能与兼容/迁移要求

- 质量门：`assembleDebug` + `:app:testDebugUnitTest` 通过；模拟器 + 真机实机冒烟（仓库质量门 ③）。
- 安全：不硬编码账号密码 / 密钥（AGENTS.md §6）；暴露面仅限登记的 12 个方法；日志脱敏（号码 / 剪贴板 / 支付参数不落日志）；白名单不因联调放宽到非 http(s)。
- 兼容：minSdk 24 / targetSdk 36 不变；运行时零三方依赖不变（单测可引入 test-only `org.json`）。
- 可观测：状态栏显示窗口栈深度与 `pushWindow` 收到的 `headers`；logcat Tag `JSBridge`。
- 迁移：JSD-001 自测页用例编号与 `errorMsg` 命名被替换，无兼容要求（demo 非生产）。

## 验收标准

| AC | 关联 | 条件 / 操作 | 可观测结果 |
| --- | --- | --- | --- |
| AC-1 | REQ-001 | 冷启动 → 分别点两个入口 → 容器内点「入口」 | 进入对应默认页；可返回入口选择页（截图） |
| AC-2 | REQ-002 / 003 / 007 | 自测页能力探测 | `JSBridgeKeys` 恰为 12 项，无缺失无多余；字段命名为 `errorMessage` |
| AC-3 | REQ-002 | 定位成功 / 拒绝授权 / 超时 | 成功 `error:null` + Number 经纬度 ≤6 位 + `coordType:'gcj02'` + `city:''` + `code:0`；拒绝 `-2`、超时 `-1` 且 `error:'1'`；4s 内返回 |
| AC-4 | REQ-002 / 004 | `pushWindow` 正常 / `url` 非法 / `interceptUrls` 非数组 | 开窗即回 `{code:0}`，新窗口加载目标且状态栏记录 headers；非法 → `-3` 不开窗 |
| AC-5 | REQ-004 | 中转页唤微信 / 唤支付宝 / `[]` / `closeWhenLaunch:true` / `popWindow` / 返回键 | 命中前缀唤端（未装 → Toast 保留）；`[]` 不拦截；成功后自动关窗一次；`popWindow` 回自测页；根 `popWindow` 回入口页；返回键逐层正确 |
| AC-6 | REQ-004 | 根窗口 `location.href='tel:…'` | 直接唤起系统拨号盘 |
| AC-7 | REQ-005 | 调 `pay` / `tradePay` / 未知；`makePhoneCall {}` | `-1 method not implemented` 且不在 keys；缺参 `-3` |
| AC-8 | REQ-006 | 跳转 `https://example.com` | 被拦截、页面不离开；`es.amap.com` 仅 DEBUG 放行 |
| AC-9 | REQ-001 | 联调清单四项（见下） | 4/4 人工通过，截图 / logcat 留证 `JSD-002/assets/` |
| AC-10 | REQ-008 | 构建 + 单测 + 文档核对 | 两命令通过；文档与代码一致 |

### 联调清单（AC-9 口径）

1. C 端登录 → 「去办理」→ 我方 entry 加载；entry URL 携带 `externalApp=fjdx`（C 端自带或地址栏补参验证）时 `window.JSBridge` 挂载、`JSBridgeKeys` 含 12 项。
2. 首页定位回调含 `city` 字段（空串），H5 走缺失兜底不报错。
3. 客服拨号调起系统拨号盘。
4. 页面返回至首屏后经 `popWindow` 关闭 WebView 回入口选择页。

## 发布条件、可观测性与回退要求

- 发布条件：AC-1~AC-10 全部通过；提交仅含 `jsbridge-android-demo/` 文件（不混入仓内其他改动）；Conventional Commits，scope `jsbridge`。
- 发布方式：个人 demo 集合仓默认分支 `next` 直接提交，无灰度 / 发布流程。
- 可观测性：状态栏 + logcat（Tag `JSBridge`）+ `JSD-002/assets/` 留证。
- 回退：revert 对应提交即可（demo 无数据迁移）。

## 依赖、风险与待决事项

### 依赖

- v2 / v1 契约文档（仓外，已读取）。
- ts-h5 测试环境 external 桥适配层（已部署，v1 形态）。

### 风险

| # | 风险 | 影响 | 缓解 |
| --- | --- | --- | --- |
| R1 | C 端页面用 `window.open` 打开 entry | 联调链路在容器处断开（未启用多窗口） | 联调首日核实；若命中需用户确认是否启用多窗口（范围变更） |
| R2 | C 端未拼接 `externalApp=fjdx` | H5 不挂载桥 | 地址栏补参验证；向 C 端提出 |
| R3 | 支付中转域名未知 | 中转页可能被白名单拦截 | TBD-1 手工补白 |
| R4 | H5 侧未落地 v2 `pushWindow` | 支付全路径不可联调 | 非本期验收项；demo 侧用中转模拟页先行验证 |
| R5 | `getAuthData` / `openShare` 为 demo 级 | 不能代表电信实现 | 不支持能力清单注明 |

### 待决事项（非阻塞）

| # | 事项 | 负责人 | 最迟决策点 | 逾期影响 |
| --- | --- | --- | --- | --- |
| TBD-1 | 支付中转页 / 重定向域名、微信 `Referer` 取值 | JohnieXu（与电信 / 后端确认） | 支付全路径联调前 | 仅影响中转页加载，不影响本期 AC |
| TBD-2 | R1 / R2 核实结论 | JohnieXu | 联调首日 | 若不满足，AC-9 需补参或记为外部依赖，不阻塞编码 |

## 决策记录

| # | 决策 | 结论 | 确认 |
| --- | --- | --- | --- |
| D1 | 桥方法集 | v2 四项 + v1 全部非支付扩展八项 = 12；`pay` / `tradePay` 不接入 | 用户，2026-12-19 |
| D2 | 本地 entry 覆盖 | 不做，联调入口仅线上测试环境 | 用户，2026-12-19 |
| D3 | 两入口配置 | 同一全量能力集 + 同一白名单 | 用户，2026-12-19 |
| D4 | 定位 `city` | 本次 Android 侧不做逆地理，固定 `''` | 用户，2026-12-19 |
| D5 | `closeWhenLaunch` | 可选参数，默认 `false`；新开 H5 中转页内 scheme 唤端成功后是否自动关闭该 WebView | 用户，2026-12-19 |
| D6 | `interceptUrls` 处理 | 前缀拦截先于白名单；按窗口独立配置；根窗口挂默认前缀；异步唤端 / 关窗；失败提示保留 | 用户，2026-12-19 |
| D7 | 需求号 | JSD-002 | 用户，2026-12-19 |
| D8 | 优先级口径 | v2 四项 + 入口 / 窗口语义 = Must；v1 八项 = Should | 用户，2026-12-19 |
| D9 | 联调验收口径 | 清单四项逐项人工通过 + 留证 | 用户，2026-12-19 |

## 证据与来源

- knowledge adapter：`local`（无 `search_knowledge` MCP；直接读取本仓 `docs/` 与仓外契约文档）。
- 契约：`电信APP能力接入方案-对外v2.md` §二 / §三 / §四 / §五；`…-对外v1.md` §三 / §4.3–4.10；`高德用车JsBrdige技术文档.md`（loader 模板、`pushWindow` 高德形态）。
- 联调入口：`local/联调入口.md`（C 端地址与步骤）。
- 代码事实：`app/src/main/java/io/github/joniexu/jsbridgedemo/bridge/{AmapJsBridge,BridgeConfig,JsResult}.kt`、`app/src/main/assets/{loader.js,test.html,bridge-demo.html}`、`MainActivity.kt`。
- 环境事实：ts-h5 测试环境 entry 返回 200；主 bundle 含 `loadJSBridge`×2 / `JSBridgeKeys`×1 / `externalApp`×2 / `pushWindow`×0（2026-12-19 实测）。
- 契约分析：`docs/domains/宿主容器与安全/唤端拦截-interceptUrls.md`。

## 评审确认

- grill-me 门禁：第 1 轮 3 题（需求号 / 优先级 / 联调验收），用户「按推荐」→ frontier 为空。
- 共同理解：用户在 Plan 轮确认「plan 定稿，开始执行」，本轮「按推荐」确认余下 3 项决策；D1–D9 均为用户确认结论，非模型假设。
- PRD 状态：**待人工评审**。只有用户明确确认本 PRD 可进入研发流程后，才开始 Phase1（`unsop-phase1-requirement-analysis`）。