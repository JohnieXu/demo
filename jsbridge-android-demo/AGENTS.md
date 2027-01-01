# jsbridge-android-demo（电信 APP JSBridge 联调 Demo）Agent 规则

> owner: JohnieXu
> updated: 2026-12-31（JSD-005：v3 两项新能力）
> 本文件是本仓库 AI 规则的**唯一真源**。

<!-- global:start 由 standards/global-standards.md 同步，勿手工修改 -->
> 归属：`unsop-core/standards`（L1 全局层）
> 适用范围：**所有仓库、所有 AI Agent 工具**。仅收录"换任何技术栈、任何团队都成立"的通用条款；技术栈相关规范一律下沉到对应 stack overlay 或仓库 `AGENTS.md`。
> 本文件会被同步进各仓库 `AGENTS.md` 的"全局规范"标记段（见 `agent-rule-sync.md`）。
> 团队特定条款（分支策略、需求号格式、评审组织、安全基线细则等）由仓库 `AGENTS.md` 覆盖。

## 1. AI 规则单一真源

- **每个仓库的 AI 规则真源是唯一的 `AGENTS.md`**，位于仓库根目录，手工维护。
- 其他工具文件（`CLAUDE.md`、`.cursor/rules/*`、`.trae/rules/*` 等）一律作为**生成物或软链**，不得手工维护，避免多份漂移。
- **禁止引入以 CLI 命令驱动的工作流框架**（如 HXFlow 等）。团队统一走"AGENTS.md + SKILL + knowledge adapter"的 Agent 原生方式。历史遗留工作流应在改造时清理。

## 2. 提交规范（Conventional Commits）

- 格式：`<type>(<scope>): <subject>`，如 `feat(order): 新增退款校验`。
- type 取值：`feat` / `fix` / `docs` / `style` / `refactor` / `perf` / `test` / `chore`。
- subject 用中文或英文均可，一句话说清"做了什么"，不写"怎么做"。
- 一次提交只做一件事；跨模块的大改拆分多次提交。

## 3. 分支策略与上线流程（占位示例）

> 这是通用示例，团队实际分支策略在仓库 `AGENTS.md` 中覆盖。

分支模型示例：`feature/<需求号-简述>` → `test` → `pre` → `master`。

- **feature**：功能开发分支，从 `master`（或团队默认）拉出；修复用 `fix/<问题号-简述>`。
- **test**：feature 开发完成后，研发**自行合并到 test 并部署测试环境**，做基础功能验证（通过是进入下一阶段前提）。
- **pre**：测试通过后，通过 **Merge Request**（或团队约定流程）合并到 pre，在预发环境做严格测试。
- **master**：预发通过后，通过 **Merge Request** 合并到 master 发布生产；合并后**在 master 打版本标签**便于追踪。
- 受保护分支禁止开发角色直接 push，具体保护规则由团队覆盖。

## 4. 代码审查标准

- **提测前研发先自查**：按团队 review 标准（仓库 `docs/review-standard.md` 或 knowledge adapter 暴露的当前生效审查规范）自行审查并修改，产出**代码审查报告**随提测材料一并提交。
- **产出方式**：优先使用团队自动审查工具（按 knowledge adapter 接入的外部审查服务）；目标态是通过 review 类 MCP 在 IDE 内一键生成（Agent 原生，不依赖 CLI）。本规范不指定具体工具，由团队在 `AGENTS.md` 中约定。
- **兜底**：自动工具不可用时按团队审查规范逐条手工自查并记录结论。
- 在研发自查基础上，提测前须完成**代码评审**，由团队约定负责人组织。
- 所有变更须经 **自动审查 + 人工评审**双重门禁。
- 自动审查报告中的 **critical 必须清零**才可合并；warning 需说明处理或豁免理由。
- 人工评审关注：业务正确性、边界与异常、安全、可维护性；不纠结格式（交给 lint）。

## 5. AI 生成代码的人工确认清单（强制）

AI 生成的代码合并前，**以下几类必须人工逐项确认，不得直接采信**：

- [ ] **复杂业务逻辑**：是否符合 `docs/domains/` 里的业务规则，而非 AI 臆测。
- [ ] **边界与异常**：空值、越界、并发、失败回滚、超时是否覆盖。
- [ ] **安全**：鉴权/越权、输入校验、敏感信息、注入风险。
- [ ] **兜底冗余**：是否存在过度防御、无意义 try-catch、重复逻辑。
- [ ] **副作用**：是否误改了需求范围外的公共逻辑/组件。

## 6. 安全基线

- 严禁把密钥、token、账号密码硬编码进代码或提交进仓库；统一走环境变量/配置中心。
- 对外接口入参必须校验；用户输入默认不可信。
- 日志与错误信息不得输出敏感数据。
- 涉及资金、权限、履约的逻辑，必须人工复核，不允许纯 AI 生成直接上线。

## 7. 文档规则（配合知识库与 AI 调用成本）

- **单文档正文 ≤ 1000 行 / ≤ 10000 token**；超限按业务子域拆分。索引类文件（如项目映射文档）豁免行数上限但需保持精炼。
- **例外：开发方案**（`docs/requirements/<需求号>/开发方案.md`）放宽至 **≤ 3000 行**（需包含技术方案/任务拆分/排期/风险/上线发布及必要代码片段）。
- 采用**两级结构**：索引文档（导航，≤100 行）→ 叶子文档（具体内容，≤1000 行）。
- 每个文档头部写**元信息块**（owner / updated / 关联文档），便于 AI 先读元信息再决定是否加载全文。
- 文档与代码**同一个 PR 提交**，保持同步。
- 业务规则遵循"**用一次沉淀一次**"：每次需求/Bug 复盘，必须回答"本次暴露了哪条未记录的业务规则"并回写 `docs/domains/`。

### 文档头部元信息模板

```markdown
> owner: <负责人>
> updated: <YYYY-MM-DD>
> related: <关联文档相对路径，逗号分隔>
```

## 8. 目录与文档命名约定（占位示例）

各业务仓库统一采用以下文档目录（具体目录结构由 stack overlay 与仓库 `AGENTS.md` 共同决定）：

```
docs/
├── ARCHITECTURE.md        # 系统架构（每仓库一份）
├── domains/<域>/          # 业务域知识：README.md(导航) + FLOW.md(流程) + 规则叶子文档
├── requirements/<需求>/   # PRD.md（需求输入）
└── retro/                 # 复盘/排查，一坑一档
```

- `<需求>` 用需求号（具体格式由 `AGENTS.md` 覆盖）；`<域>` 用小写英文域名（如 `order`）。

## 9. 研发流程（占位示例）

> 团队实际流程在仓库 `AGENTS.md` 中覆盖；core 仅声明通用原则。

- 流程分阶段：需求评审前 → 需求评审后 → 开发 → 测试 → 上线。
- AI 承担方案与编码产出，人工把关方案评审、代码评审与提测门禁。
- **开发方案**：所有需求均需编写开发方案（`docs/requirements/<需求号>/开发方案.md`），**AI 依据该文档实施**。
- 多人、跨领域或跨项目需求在需求分析阶段必须逐项确认每套非取消子方案的具体责任人。
- 上下文加载顺序：L1 定位仓库 → L2 理解工程 → L3 理解业务 → L4 产出方案。
- 检查点 2 = 团队方案评审；检查点 3 = 团队代码评审 + 提测门禁。

## 10. AI 代码生成度量口径（参考）

采用**分层加权**，不搞一刀切：

| 代码类型 | AI 生成目标 |
| --- | --- |
| 样板/脚手架/CRUD/类型 | 90%+ |
| 通用组件/工具函数 | 75%+ |
| 复杂业务逻辑/交互 | 50%+ |

按各类实际代码量加权到整体 **70%+**。宁可复杂逻辑少凑数，也不牺牲质量。团队可调整具体目标值。

## 11. 提示词库

- 团队所有系统提示词集中在知识库的 `prompts/` 目录，通过 Git MR + review 管理，不散落在个人聊天记录。
- 每个场景一个文件（开发方案/代码审查/Bug定位/业务沉淀/通用规范），SKILL 头部声明引用。
- 好提示词沉淀进 `prompts/`，修改走 MR → 基建负责人 review → 合并 → knowledge adapter 自动拉取生效。
- 详细管理规则见 `prompts/README.md`（团队覆盖）。

## 12. AI 强制行为规则

> 本规则注入到所有仓库 `AGENTS.md` 的全局段（由 `unsop-sync-global-section.mjs` 自动同步），AI 打开仓库即生效。

1. **写任何代码前**，先按 `Stack Overlay.knowledge-adapter` 检索相关业务规则和已有方案；不存在业务规则时标注"待确认"。
2. **写开发方案前**，先按 L1→L4 加载上下文（读 `AGENTS.md` → `docs/ARCHITECTURE.md` → 业务域文档 → PRD）。
3. **遇到不确定的业务规则**，禁止臆测，必须先检索 domain 文档或标注"待确认"。
4. **按开发方案执行时**，必须逐个 TASK 走完整流程：①复述（目标/依赖/约束/计划）→ ②编码（按方案复用组件、接口、边界）→ ③自测（逐条 AC 检查，未通过自动修正重测，最多 3 轮）→ ④知识沉淀（全部 TASK 完成后，汇总新知识写入 `docs/domains/` 或 `docs/retro/`，输出沉淀清单，人工确认后与代码同一 PR 提交）。不可跳过任何阶段。
5. **提交代码前**，对照第 5 条"AI 生成代码人工确认清单"逐项检查。

> 以上规则注入到所有仓库 AGENTS.md 全局段，AI 打开仓库即生效，人工无需提示。
<!-- global:end -->

## 一、本仓库技术形态

- 项目：jsbridge-android-demo —— 电信 APP JSBridge 联调 Demo 的 Android 宿主工程。承载需求号 **JSD-001**（电信 APP JSBridge 联调 Demo），对外提供 `window.JSBridge.call(name, params, cb)`（方案 A 契约）原生能力通道，供我方 H5 与高德打车 H5 联调验证。
- 技术栈：
  - 语言/框架：Android 原生 + **Kotlin 2.0.21**
  - 构建：**AGP 8.13.1** + **Gradle 8.13**（wrapper，`gradle/wrapper/`）
  - JDK：**17**（Temurin 17.0.17），`compileOptions`/`kotlinOptions` 均 target 11
  - SDK：`compileSdk 36` / `minSdk 24` / `targetSdk 36`
  - 三方依赖：**UI 层 AndroidX Material 1.14.0**（JSD-003：BottomSheet / Toolbar 导航栏 / Switch；JSD-004：MaterialCardView / Chip / MaterialButton 胶囊 FAB / TextInputLayout / IconButton；传递 appcompat 1.7.0 / core 1.16.0）；**桥能力层无三方依赖**（WebView / LocationManager / ClipboardManager / Intent 均为 framework API，定位走系统 `LocationManager` + 自实现 WGS84→GCJ02 转换）；高德 SDK 未接入
- 运行环境：
  - Android SDK：`D:\Programs\Android\SDK`（写入 `local.properties`，**不入库**）
  - `GRADLE_USER_HOME`：`G:\gradle`（**命令行构建必须显式设置**，否则会退化到 `C:\Users\<user>\.gradle` 重新下载 Gradle 发行版）
  - JDK 17 已在 PATH；`adb` / `emulator` 不在 PATH，需用 `D:\Programs\Android\SDK\platform-tools`、`D:\Programs\Android\SDK\emulator` 全路径
  - 可用 AVD：`Medium_Phone_API_36.1`、`Small_Phone`
- 常用命令（原样可用，命令行构建前先设 `$env:GRADLE_USER_HOME = "G:\gradle"`）：
  ```powershell
  # 编译 debug 包
  .\gradlew.bat :app:assembleDebug
  # 单元测试（坐标转换等纯逻辑；quality gate 之一）
  .\gradlew.bat :app:testDebugUnitTest
  # 安装到已连接设备/模拟器
  .\gradlew.bat :app:installDebug
  # 产物位置
  app\build\outputs\apk\debug\app-debug.apk
  ```
  ```powershell
  # 模拟器与调试
  & "D:\Programs\Android\SDK\emulator\emulator.exe" -avd Medium_Phone_API_36.1 -no-snapshot-save
  & "D:\Programs\Android\SDK\platform-tools\adb.exe" install -r app\build\outputs\apk\debug\app-debug.apk
  & "D:\Programs\Android\SDK\platform-tools\adb.exe" shell am start -n io.github.joniexu.jsbridgedemo/.MainActivity
  & "D:\Programs\Android\SDK\platform-tools\adb.exe" shell screencap -p /sdcard/s.png
  ```
- 目录结构（JSD-002 起）：
  ```
  jsbridge-android-demo/
    app/src/main/java/io/github/joniexu/jsbridgedemo/
      HomeActivity.kt           # LAUNCHER：入口选择「主次卡片」（① 能力自测 / ② 电信 H5 联调）+ 可折叠联调说明卡（JSD-004）
      MainActivity.kt           # WebView 容器：全屏窗口栈宿主 + 胶囊 FAB「调试」（数字未读）+ BottomSheet 调试面板（头部「返回入口」+ 地址 / 定位 / 窗口 / 日志四卡；JSD-004）；返回键；onDestroy 释放
      log/StatusLog.kt          # 调试日志：环形 200 行 + 时间戳 + 未读计数 + 同步 logcat（JSD-003）
      ui/UrlDisplay.kt          # 面板副标题 URL 简写（纯 Kotlin + JVM 单测，JSD-004）
      bridge/
         BridgeConfig.kt         # 契约常量：14 方法集（12 + v3 两项）、默认唤端前缀、白名单、DEBUG 虚拟主机
        BridgeParams.kt         # 入参解析（纯 Kotlin + org.json，JVM 单测）
        JsResult.kt             # 回调载荷（统一 errorMessage；定位 v2 形态）
         AmapJsBridge.kt         # @JavascriptInterface 原生通道（14 方法，每窗口一个实例），回调必达
      window/
        NavBarPolicy.kt         # pushWindow 导航栏规则（纯函数，JVM 单测）：总闸 → hideBar=1 → title → h5Title=1 → 无栏
        BridgeWindow.kt         # 一个窗口 = rootView(MaterialToolbar 可选 + WebView) + 专属桥实例 + 拦截策略；导航拦截顺序；注入
        WindowStack.kt          # 窗口栈：push / pop / 返回键 / 重置 / 释放；导航栏总闸 masterNavBarEnabled
        SystemBarController.kt  # 系统栏宿主控制器（JSD-005）：容器形态 A/B 开关 + insets 记录换算 + 状态栏样式
      location/                 # 定位三档（不变）：LocationProvider / System / Mock / Amap(降级) / CoordinateConverter
    app/src/main/assets/
      loader.js                 # JS 门面：window.loadJSBridge / window.JSBridge / JSBridgeKeys（14 项）
      test.html                 # 内置自测页：自动用例 01~12 + 23~25；手动 13~27；v3 自绘导航 + env() 一致性核对
      pay-transit.html          # 支付中转模拟页（pushWindow 新窗口内验证唤端 / 自动关窗 / popWindow）
      bridge-demo.html          # 页面侧 loadJSBridge 最小参考实现（v2，给 H5 侧 / 电信侧照抄）
    app/src/test/java/io/github/joniexu/jsbridgedemo/
      bridge/BridgeParamsTest.kt, bridge/JsResultTest.kt, location/CoordinateConverterTest.kt, log/StatusLogTest.kt, window/NavBarPolicyTest.kt
    tools/
      cdp-eval.ps1              # WebView 远程调试求值助手（-UrlMatch 可按 URL 选窗口）
    docs/                       # 需求档案、架构、业务域、复盘
  ```

## 二、本仓库特有规范 / 对全局的覆盖

### 需求号规则

- 需求号格式：`JSD-<三位序号>`（本仓库局部编号，独立于 h5 侧 `1004666`）。
- 需求档案目录：`docs/requirements/<需求号>/`，含 `PRD.md`、`JSD-xxx-需求分析.md`、`开发方案.md`、`REASONING.md`、`进度.json`。

### JSBridge 契约（方案 A，安全硬要求）

1. **协议**：`window.JSBridge.call(method, params, cb)`；`window.JSBridgeKeys` 暴露已实现方法名。
2. **回调必达**：成功/失败/取消一律回调且只回调一次，**禁止静默**；统一键 `errorMessage`（`code`：`0` 成功 / `-1` 通用失败 / `-2` 用户取消或拒绝授权 / `-3` 参数错误）；定位失败额外用 `{ "error": "1" }` 表达。
3. **注入**：`loader.js` 只定义 `window.loadJSBridge`，由**页面侧调用**完成挂载；原生侧每个窗口、每次 `onPageStarted` 注入 `loader.js`（覆盖跳域名后的新文档）。
4. **方法集（14 个，仅此 14 个；JSD-002 定 12 个，JSD-005 增 v3 两项）**：v2 四项 `makePhoneCall` / `getCurrentLocation` / `pushWindow` / `popWindow` + v1 八项扩展 `setClipboard` / `hideKeyboard` / `openMapNavigation` / `getSystemInfo` / `getAppName` / `setTitle` / `openShare` / `getAuthData` + v3 两项 `getSystemBarHeight` / `setSystemBarStyle`。**不接入** v1 支付 `pay` 与高德 `tradePay`（调用回 `method not implemented`）。契约真源以 v3 为基准（v2 内容 v3 未改动），扩展方法按 v1，v3 新增按 §4.5/§4.6；冲突与命名以 v3 为准。
5. **坐标口径**：浮点度数（Number）、**GCJ-02**、≤6 位小数为精度上限非定长、**禁止 ×10⁶ 整型**；系统定位 WGS-84 必须转换后再回传；定位回调固定携带 `city`（JSD-002 本次为空串）/ `coordType:'gcj02'` / `code`。
6. **窗口语义**：`pushWindow` 开窗即回调，`url` 必须为 http/https 且过白名单；`headers` 仅首次加载附加；`popWindow` **直接关闭发起调用的窗口**（根窗口关闭容器），不用 `goBack()` 代替；返回键按「top 可后退 → 栈 → 关闭容器」。
7. **唤端拦截**：`interceptUrls` 前缀匹配**先于**白名单判断（否则 scheme 被白名单先吞）；按窗口独立配置，根窗口挂默认前缀 `["alipay","weixin","sms","tel"]`；唤端与自动关窗均异步执行，同一窗口只自动关一次；未安装目标 APP 时提示并保留窗口。规则详见 `docs/domains/宿主容器与安全/唤端拦截-interceptUrls.md`。
8. **窗口导航栏（JSD-003）**：根窗口永不建栏；`pushWindow` 窗口按五级规则——① 面板总闸关 → 无栏；② `url` query `hideBar=1` → 无栏（覆盖 title）；③ `title` 非空 → 有栏标题=title；④ `url` query `h5Title=1` → 有栏标题取网页标题（持续跟随）；⑤ 其余 → 无栏。导航栏仅返回键 + 标题，返回键与系统返回键同语义（可后退 → 页面侧 `history.back()`；否则关窗）；`setTitle` 更新发起窗口的栏标题，无栏仅记日志。口径参照中旅 Flutter 体系（`title` / `hideBar` / `h5Title`），电信侧支持情况见 JSD-003 TBD-2。规则详见 `docs/domains/宿主容器与安全/窗口导航栏-hideBar-h5Title.md`。
9. **系统栏与容器形态（JSD-005，v3 §4.5/§4.6/§5.3-6）**：容器形态 A/B 由调试面板「沉浸式」开关控制（默认 A 非沉浸＝原 fitsSystemWindows 等价行为；B 沉浸＝`SystemBarController` 清零 padding 并透传 insets），**A/B 切换立即生效**；`getSystemBarHeight` 回 CSS 像素（dp）数值（A 形态恒 0，B 形态取最近一次系统栏 insets 换算，两位小数），且必须与 WebView 内 CSS `env(safe-area-inset-*)` 一致（A 消费 / B 透传保证）；`setSystemBarStyle` 入参 `{ dark: boolean }`（缺 / 非 boolean 回 -3），dark=true → 状态栏浅色图标，多次调用以最后一次为准；根窗口（H5 自绘导航）无栏，有栏窗口的原生工具栏在 B 形态下由 insets 顶部避让。

### 域名白名单（安全）

- 白名单：`ts-h5.ourtour.com`、`pre-h5.ourtour.com`、`pro-h5.ourtour.com`、`callcenter-test.ctgbs.com`、`callcenter.ctgbs.com`、`101.132.149.149`（C 端联调登录页，按 host 匹配端口不限）、`pre-hailing.amap.com`、`dache1.amap.com`、`uri.amap.com`、`file:///android_asset/`；支付中转域名待双方确认后补充（`BridgeConfig.PAGE_WHITELIST` 留有 TODO）。
- DEBUG 构建额外放行：`es.amap.com`（高德环境能力测试页）、`demo.local`（自测用虚拟 https 主机，`shouldInterceptRequest` 映射到 assets，仅 DEBUG）。
- 三处校验：URL 输入框、`pushWindow.url`（程序化 `loadUrl` 不经 `shouldOverrideUrlLoading`）、主框架 http(s) 导航。白名单**只管页面加载，不管 XHR**。

### 密钥与安全

- **高德定位 SDK key 不入库**（`local.properties` / 环境变量注入；当前工程未接入高德 SDK，见 `docs/ARCHITECTURE.md`）。
- `addJavascriptInterface` 暴露面仅限白名单页面（每窗口一个 `__amapNative` 实例）；不得新增未登记的 `@JavascriptInterface` 方法。
- **凭据不入库**：C 端联调账号密码由人工输入，不写入代码 / 文档；日志脱敏（号码只记存在、剪贴板只记长度、支付参数不落日志、`headers` 只记 key 与 `Referer`）。
- **明文 http 例外**：C 端登录页为 http，demo 开启 `usesCleartextTraffic="true"`（非生产例外，生产实现应改用 network security config 限定域名）。
- 本工程是 **demo，非生产**：无混淆、无加固、无发布流程。

### 与全局规范的差异

- **分支/上线**：本仓为个人 demo 集合仓，产物直接在仓库默认分支提交（`next`），不走上灰度/预发流程。
- **质量门**：① 编译通过（`assembleDebug`）；② 单元测试通过（`:app:testDebugUnitTest`）；③ 真机/模拟器实机冒烟（内置自测页逐项验证）。验证结论与截图落在 `docs/requirements/<需求号>/assets/`（模拟器 + `device/` 真机）。
- **产物构建**：CI 使用 `.github/workflows/jsbridge-android-demo.yml`，通过 Actions Artifacts 上传 debug APK（artifact 名 `jsbridge-android-demo-debug-apk`）；完整流程见仓库根 `docs/ci/artifacts.md`。
- **Release**：推送 `jsbridge-android-demo/v*` tag 时使用 `.github/workflows/jsbridge-android-demo-release.yml` 创建 GitHub Release，并上传 `jsbridge-android-demo-<version>-debug.apk`；Release 仍是 demo 级 debug 包，不含签名发布。
- **提交规范**：沿用全局 Conventional Commits，scope 用 `jsbridge`（如 `feat(jsbridge): 新增定位三档抽象`）。

## Stack Overlay

- primary: native
- secondary: []
- knowledge-adapter: local
- runtime-smoke: none
- design-source: spec
- ui-mode: none

## 三、业务与文档指路牌

- 业务规则见 `docs/domains/`
- 系统架构见 `docs/ARCHITECTURE.md`
- 历史坑见 `docs/retro/`
- 需求档案见 `docs/requirements/`（每个需求号一个目录）
- 契约真源（仓外，只引用不复制）：`h5-journey-monorepo` 的《电信APP能力接入方案-对外v3.md》§二/§四/§五（v2 基准内容 v3 未改动）与《…-对外v1.md》扩展方法、《高德用车JsBrdige技术文档》；仓内分析见 `docs/domains/宿主容器与安全/唤端拦截-interceptUrls.md`
- 团队知识库：通过 knowledge adapter 检索（`knowledge-adapter: local`，读取本仓 `docs/` 下的规范与产物）
