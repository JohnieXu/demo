# JSD-005 CodeReview 过程（Phase4）

> 审查基准：`AGENTS.md` 全局规范段 §2~§7（L1）+ 本仓「契约关键约定 / 域名白名单 / 密钥与安全」+ v3 契约原文
> 审查方式：无 review MCP / 无 `docs/review-standard.md` / 无 native overlay → 逐条手工自查（knowledge adapter: local），与 JSD-002~004 同口径
> 日期：2026-12-31 ｜ 审查人：AI 自查（owner 授权单轮全链路；§5 人工确认清单见文末）

## 一、审查范围

19 个变更文件 + 新增 `SystemBarController.kt`（共 +414/−60，含文档）；重点：新增 `@JavascriptInterface` 暴露面、insets 消费/透传语义、页面 JS、字符串资源。

## 二、逐项检查

| # | 检查项（依据） | 结论 |
| --- | --- | --- |
| C-1 | 方法集与 AGENTS.md / 开发方案同步（本仓约定） | ✅ BridgeConfig / loader / AGENTS / ARCHITECTURE 四处一致（14 项） |
| C-2 | 未登记方法不得出现（§4.7-4） | ✅ 用例 01 断言 keys=14 且无泄漏；pay / tradePay 仍回 method not implemented（用例 09 回归通过） |
| C-3 | 回调必达且只达一次（§二） | ✅ 两方法所有分支（成功 / -3 / 异常 catch）均 deliver；getSystemBarHeight 无失败分支（纯读值）；loader settle 幂等 |
| C-4 | JavaBridge 线程 → UI 切主线程（retro） | ✅ setSystemBarStyle 在 mainHandler.post 内操作 window；getSystemBarHeight 只读 @Volatile 值（线程安全）后经 deliverOnMain |
| C-5 | 窗口销毁后迟回调不触碰 WebView（F-1 口径） | ✅ 沿用 BridgeWindow.destroyed 丢弃机制（本期未新增异步延迟路径） |
| C-6 | 入参校验显式 -3（§4.6 + 本仓纪律） | ✅ BridgeParams.systemBarStyle；4 个单测覆盖 |
| C-7 | 日志脱敏（全局 §6） | ✅ 新增日志仅方法名 / dark 布尔 / 高度 dp 数值（非敏感）；不落 URL query / 用户数据 |
| C-8 | addJavascriptInterface 暴露面（本仓安全基线） | ✅ 每窗口一个 `__amapNative` 实例机制不变；新增 2 方法均在登记清单内 |
| C-9 | 域名白名单不受影响 | ✅ 白名单零改动；file:// 导航仍被拦截（R-6）；demo.local 仅 DEBUG |
| C-10 | insets 语义（§4.5 一致性） | ✅ A 消费 / B 透传同源；冒烟两形态 0/0 与 24/24 双向核验 |
| C-11 | 数值非负与上限（§4.5「0 或正数」） | ✅ pxToDp 对 px≤0 / density≤0 回 0；单测覆盖 0 值形态 |
| C-12 | 等价重构纪律（JSD-004 基线零回归） | ✅ A 形态像素对照（jsd005-02 vs jsd005-12）与 JSD-003 容器 bounds 一致；v2/v1 十二方法用例 01~12 两形态全过 |
| C-13 | 过度防御检查（最小化设计） | ✅ 无多余 try-catch（仅沿既有模式）；setSystemBarStyle 不做状态还原（R-4）；B 形态不持久化 |
| C-14 | 需求范围外公共逻辑误改 | ✅ NavBarPolicy / StatusLog / 定位 / 拦截逻辑零触碰；改动全部在 JSD-005 影响面清单内 |
| C-15 | 提交规范（全局 §2） | ✅ Conventional Commits scope=jsbridge；一次提交一件事（feat 与 docs 分离或单 feat 含档案——见研发报告提交策略） |

## 三、发现与处置

| # | 级别 | 发现 | 处置 |
| --- | --- | --- | --- |
| R-01 | info | `strings.xml` 新增 / 修改行缩进 2 空格，与文件既有 4 空格不一致 | **已修复**（统一 4 空格）+ 重新构建通过 |
| R-02 | info（保留） | `test.html` body padding 以两条规则表达（`padding:12px` 后接 `padding-top/bottom` 覆盖） | **保留**：CSS calc+env 为加载期兜底、JS 为桥值精调，分层是有意设计；已加注释 |

**critical 0 / warning 0 / info 2（1 修复 1 豁免）**

## 四、复测

R-01 修复后：`assembleDebug` ✅ + `testDebugUnitTest` 57/57 ✅；模拟器快速复验（形态 A 布局像素 / 自动用例抽测 01/23/24/25）✅。

## 五、AI 代码人工确认清单（全局 §5，提请 owner 知悉）

- [x] 复杂业务逻辑：对照 v3 契约原文逐条核对（编码报告 §三符合性表）；
- [x] 边界与异常：insets 未派发（0 值）、density 非法（回 0）、paramsJson 空 / 非法（-3）、窗口销毁迟回调（丢弃）——均有断言或沿用既有机制；
- [x] 安全：新增方法暴露面已登记；无敏感信息入日志；白名单零改动；
- [x] 兜底冗余：无无意义 try-catch；无未使用的状态还原；
- [x] 副作用：monorepo 与其他子项目零改动（git 状态核验）；
- [ ] **owner 复核建议项**：B 形态 FAB 与手势条重叠的视觉容忍（编码报告 §四-2）；真机（Redmi K30，Android 12）复验待设备连接。

## 六、2027-01-01 第二轮独立评审（Phase4 复核）

> 触发：用户显式要求按 unsop Phase4 复审提交 `35e1cb2`，并核对新增能力的页面 UI。
> 基线：`35e1cb2`（parent `55edc8c`）。规范：根/子项目 `AGENTS.md` + TeamAI 同步范围 `D:\DevCache\.teamai\docs\frontend\standards\code-review-standard.md`（全文）；Vue / Pinia / 交易安全专项未命中，未读取。后台 UI 规范不适用（本项目非云管家 / 运营后台 / B 转 C 后台）。
> 执行证据：`JAVA_HOME=D:\DevCache\jdk\jdk-21.0.13.1+2` 下复跑 `assembleDebug` / `testDebugUnitTest` 成功；JVM 测试 57/57（BridgeParams 17、JsResult 9、Coordinate 6、StatusLog 6、UrlDisplay 5、NavBarPolicy 14）。另逐帧查看已归档关键截图并做静态复审。

### 复审确认项

| # | 结论 | 证据 |
| --- | --- | --- |
| R-03-confirm | 14 项方法登记一致，v3 能力已暴露且未泄漏 | `BridgeConfig.SUPPORTED_METHODS`、`loader.js SUPPORTED`、`test.html EXPECTED` 均为 14；用例 01 截图 `jsd005-11` 实际 `JSBridgeKeys` 也含两项新方法 |
| R-04-confirm | `setSystemBarStyle` 参数校验、线程切换和回调分支完整 | `BridgeParams.systemBarStyle` 仅接受 boolean；非法分支 -3；成功/异常均 `deliverOnMain`；BridgeParams 4 项单测覆盖 |
| R-05-confirm | 高度换算和 A/B 口径核心正确 | `SystemBarController` A 消费 / B 透传；px→dp 两位小数且负值回 0；A/B 截图与冒烟报告中 0/0、24/24 证据一致 |
| R-06-confirm | 状态栏明暗视觉联动正确 | `isAppearanceLightStatusBars = !dark`；`jsd005-09`（深图标/浅头）与 `jsd005-10`（浅图标/深头）视觉一致 |
| R-07-confirm | H5 自绘导航避让与返回语义主体符合契约 | `layoutAppbar` 优先桥值、失败回 `env()`；`history.length > 1` 走 back，否则 `popWindow`；归档 UI dump 有关闭回入口证据 |

### 复审发现

#### 🔴 必须修复

1. **[app/src/main/java/io/github/joniexu/jsbridgedemo/window/BridgeWindow.kt:93-97](../../../app/src/main/java/io/github/joniexu/jsbridgedemo/window/BridgeWindow.kt)** B→A 切回后，既有有栏窗口的原生 toolbar 可能保留状态栏 padding。
   - 触发条件：A 初始 → 开 `title` 有栏窗 → 面板切 B（子级 listener 设置 `toolbar.paddingTop = insets.top`）→ 不关窗再切 A。
   - 证据与判断：`SystemBarController.attach()` 在 A 形态返回 `WindowInsetsCompat.CONSUMED`，不会再派发给 `BridgeWindow.rootView` 的 listener；而代码中只有 B 分支把 toolbar padding 设为 `insets.top`，没有 A 回退时清零路径。已归档证据仅覆盖“A 初始 toolbar”和“B toolbar”，缺少“B 有栏窗切回 A”用例。
   - 影响：违反调试开关“立即生效于当前容器”的预期；A 形态下既有有栏窗顶部出现多余状态栏空白，返回键/标题下移。
   - 最小修复建议：形态切换时显式通知现存 `BridgeWindow` 重新按当前形态落位；或在 A 分支不直接 `CONSUMED`，保证子窗口收到零 insets 并重算 padding。修复后补 A→B→A 且有栏窗保持打开的像素回归。

#### 🟡 建议修复

1. **[app/src/main/assets/bridge-demo.html:42](../../../app/src/main/assets/bridge-demo.html)** 参考页仍写 `JSBridgeKeys` 为 12 项，与本次 14 项契约不一致。
   - 触发条件：H5 侧打开 bridge-demo 参考页并按正文抄接入说明。
   - 证据：`BridgeConfig` / `loader.js` / 用例 01 均为 14 项；页面同卡片正文仍写“12 项”。标题保留 v2 可视为历史样本，但方法数量是当前事实，已过期。
   - 影响：接入方可能按过期能力集做探测或文档判断。
   - 最小修复建议：正文改为 14 项；如需保留 v2 样本语义，可加说明“v2 基线 + v3 后实际能力集以 `JSBridgeKeys` 为准”。

2. **[app/src/main/assets/bridge-demo.html:5-11](../../../app/src/main/assets/bridge-demo.html)** 增加 `viewport-fit=cover` 后未补顶部 / 底部安全区预留。
   - 触发条件：B 沉浸形态下从自测页进入 bridge-demo，WebView 内容延伸到系统栏与手势条下。
   - 证据：该页仅新增 `viewport-fit=cover`，`body` 仍固定 `padding:14px`；对比 `test.html` 有 top/bottom `env()`，`pay-transit.html` 有 bottom `env()`。
   - 影响：标题/首屏内容可能贴近状态栏，底部内容可能被手势条遮挡，削弱参考页在沉浸形态下的 UI 示范一致性。
   - 最小修复建议：按页面语义增加 `padding-top: calc(14px + env(safe-area-inset-top))` 与 `padding-bottom: calc(14px + env(safe-area-inset-bottom))`，或限制该参考页只在 A 形态示范。

#### 🔵 优化建议

1. **[app/src/main/assets/test.html:31-37](../../../app/src/main/assets/test.html)** 新增自绘导航使用硬编码颜色和像素常量（44px、56px、`#10131a` 等）。
   - 当前仓库无移动端设计系统变量，且 self-test 页为独立 assets demo；不按 🔴/🟡 阻塞。若后续作为正式 H5 组件沉淀，建议抽成 CSS 变量/共享导航组件并注释 44 + 12 + 桥值 的来源。

### UI / 组件资产核查

- 组件检索范围：`app/src/main/assets/*.{html,js}` 与 `app/src/main/{java,res}` 中 `appbar`、`toolbar`、`navbar`、`header`、`button`、`Material*`。
- 结论：H5 侧当前无共享导航/按钮组件，`test.html` 新增 appbar 属自测页内实现，未见可复用共享资产；原生有栏窗继续复用 `MaterialToolbar`，调试开关复用 `MaterialSwitch`/`BottomSheetDialog`，符合项目既有做法。
- Figma 映射：不适用。本需求 Stack Overlay 为 `design-source: spec`，无定稿 Figma；UI 验收以 v3 契约 §4.5/§4.6/§5.3 与归档截图为准。
- 视觉证据：`jsd005-02`（A）、`jsd005-06/08`（B）、`jsd005-07`（B 有栏窗）、`jsd005-09/10`（明暗）已查看；`jsd005-11` 同时证实 bridge-demo 的“12 项”文案过期。通用前端规范中的硬编码颜色/像素仅记优化项。

### 复审结论

两项新桥能力的契约解析、结果载荷、参数校验、线程纪律、状态栏样式和 A/B 高度核心实现通过复测；但存在 1 个 UI 形态切换回归缺口（🔴）和 2 个参考页/沉浸 UI 质量问题（🟡）。按审查门禁，🔴 修复并补回归前不建议作为 Phase5 最终放行；🟡 需修复或由 owner 明确豁免。

## 七、2027-01-01 修复与回归闭环

> 触发：用户确认修复第二轮评审 🔴 / 🟡 并补充回归验证。

### 修复内容

| 原发现 | 修复 | 处理结果 |
| --- | --- | --- |
| R-08 🔴：B→A 切回后 toolbar padding 残留 | `SystemBarController` A 形态不再返回 `CONSUMED`，改为派发 systemBars / displayCutout 为 `Insets.NONE` 的 insets；子窗口 listener 可收到零值并清零 toolbar padding | **已修复** |
| R-09 🟡：bridge-demo 能力数文案过期 | 参考页说明改为“14 项；v2 基线 12 项 + v3 两项” | **已修复** |
| R-10 🟡：bridge-demo 有 `viewport-fit=cover` 但无安全区避让 | body top/bottom 改为 `calc(14px + env(safe-area-inset-top/bottom))` | **已修复** |

### 回归验证

1. JVM / 构建：JDK 21 复跑 `:app:assembleDebug` 与 `:app:testDebugUnitTest` 成功；6 个 suite 共 57/57 通过。
2. Toolbar B→A 回归：API 37 模拟器（1080×2400 @420dpi）中保持有栏窗切换。
   - B 形态 `dumpsys`：`windowContainer` y=0，`MaterialToolbar` `0,0-1080,210`，标题 y=94，返回键 y=73，WebView y=210。
   - 切回 A 后 `dumpsys`：`windowContainer` y=63，`MaterialToolbar` `0,0-1080,168`，标题 y=41，返回键 y=10，WebView y=168；toolbar 内部状态栏 padding 已清零。
   - 截图 / 视图层级：`jsd005-22-fix-toolbar-b-recheck.*`、`jsd005-23-fix-toolbar-a-restored-recheck.*`。
3. bridge-demo UI 回归：CDP 读取 computed padding。
   - A：`padding-top=14px`、`padding-bottom=14px`，`JSBridgeKeys.length=14`。
   - B：`padding-top=38px`、`padding-bottom=38px`（14px 页面边距 + 24px 系统安全区），`JSBridgeKeys.length=14`。
   - 截图：`jsd005-24-fix-bridge-demo-a.png`、`jsd005-25-fix-bridge-demo-b.png`。
4. 全量自动用例复跑：修复后 A 形态 15/15，B 形态 15/15；A 桥/env = 0/0，B 桥/env = 24/24。截图：`jsd005-27-fix-auto-a.png`、`jsd005-28-fix-auto-b.png`。
5. 稳定性：回归窗口内 logcat 无 `FATAL EXCEPTION` / `ANR in io.github.joniexu` / 应用进程死亡匹配。

### 闭环结论

第二轮评审 🔴 1 项、🟡 2 项均已修复并回归通过；当前无未闭环 critical / warning。🔵 硬编码样式仍为可维护性优化项，不阻塞放行。
