# 交接说明（HANDOFF）

> 写给接手会话：本文是本仓需求的**当前状态入口**（JSD-004 为当前需求，JSD-003 / JSD-002 / JSD-001 为前序）。
> JSD-004 读本文 §〇 + `requirements/JSD-004/{PRD,开发方案,JSD-004-研发报告}.md`；JSD-003 读 §〇b + `requirements/JSD-003/{PRD,开发方案,JSD-003-研发报告}.md`；JSD-002 读 §〇c + `requirements/JSD-002/{PRD,开发方案,JSD-002-研发报告}.md`；JSD-001 读 §一~§七 + `requirements/JSD-001/`。
> 更新时间：2026-12-19 ｜ 最近更新：**JSD-004 Phase5 收口（通过）；Phase4 critical 0，置信度高 7 / 低 0；真机 + 模拟器 + Small_Phone 冒烟完成；已提交推送 next**

## 〇、JSD-004 现状（2026-12-19，Phase5 收口·通过·**已提交推送 next**）

- **需求**：入口选择页与调试面板 UI 重设计——入口页「主次卡片」、胶囊 FAB「调试」+ 数字未读、面板「头部 + 地址 / 定位 / 窗口 / 日志四卡」、状态栏 surface 同色；Material 3 对齐、功能等价（桥 / 窗口栈 / 白名单 / 注入 / `StatusLog` / 页面资源 / 导航栏语义零改动）。
- **产物**：`requirements/JSD-004/` 下 PRD v1 / 需求分析 / 开发方案（基线表 14 行）/ REASONING / 进度.json / 编码完成报告 / 冒烟执行报告 / 提测影响范围（含 §八）/ CodeReview 过程 / 模块置信度清单 / 研发报告 / 人工干预汇总 / 知识资产候选清单 / assets（模拟器 7 + dump；真机 38）。
- **代码**（仅本仓，app 修改 7 / 新增 23 + 测试 1 / 删除 1）：`HomeActivity.kt` + `activity_home.xml`（主次卡片 / 可折叠说明）、`MainActivity.kt`（胶囊 FAB / 数字徽标 / 面板头部与四卡 / `UrlDisplay` 副标题 / `renderLog` 改 `scrollTo`）+ `activity_main.xml` + `dialog_debug_panel.xml`、`ui/UrlDisplay.kt` + `UrlDisplayTest`、`themes.xml`（状态栏两属性）、10 个 vector 图标 / 7 个 shape / `item_tier*` / `colors.xml`、`strings.xml`；`bridge/*` `window/*` `location/*` `log/StatusLog.kt` `assets/*` `build.gradle.kts` 零 diff。
- **验证**：单测 **51/51**；`assembleDebug`（APK 8.13MB，零新增依赖）；JSD-003 AC-1~26 **26/26** + 本期 AC-1~19 **19/19**；自测页 12/12；手动 13~18；联调桥层 4/4；真机 WebView 2305/2400、模拟器 `[0,63][1080,2337]`；FATAL 0。
- **运行时事实 / 沉淀**：① 面板内层 `fullScroll` 取焦点会把小屏面板顶部顶出 → 改 `scrollTo`（retro + 域已知坑）；② AI 会话脚本注意（.NET CWD / 数组优先级 / `$pid`）入 `BUILD.md`；③ 入口页 / FAB / 面板 / 状态栏描述同步 `AGENTS.md` / `ARCHITECTURE.md`；④ 发布后修复（2026-12-20 用户实测）：开面板不自动弹软键盘 + 日志区改 `NestedScrollView` 独立滚动（可选中移除，见域 README 已知坑 / retro 合集坑 5~6）。
- **已裁决**（2026-12-19）：AC-19 四项走查差异接受；K-1~K-4 确认；已提交推送 `next`（范围仅 `jsbridge-android-demo/`）。**待人工**：§5 AI 代码清单 5 项；联调首日 C 端真实链路复核。
- **Phase6**：不适用（`runtime-smoke: none`）。
## 〇b、JSD-003 现状（2026-12-19，Phase5 收口·有条件通过·**已提交推送 next**）

- **需求**：容器页调试区弹层化（WebView 全屏 + FAB + Material BottomSheet 调试面板）+ `pushWindow` 窗口原生导航栏（中旅同构 `title` / `hideBar=1` / `h5Title=1` 五级规则）；引入 AndroidX Material 1.14.0。
- **产物**：`requirements/JSD-003/` 下 PRD v2 / 需求分析 / 开发方案 / REASONING / 进度.json / 编码完成报告 / 提测影响范围（含 §八 集成验收）/ 冒烟执行报告 / CodeReview 过程 / 模块置信度清单 / 研发报告 / 人工干预汇总 / 知识资产候选清单 / assets（模拟器 3 + dump；真机 45 + logcat + AC-1 测量记录）。
- **代码**（仅本仓，37 文件变更 / 新增）：`log/StatusLog.kt`、`window/NavBarPolicy.kt`、`window/{BridgeWindow,WindowStack}.kt`（rootView / 总闸 / 返回键）、`MainActivity.kt` 重写（全屏 + FAB + 面板）、`res/layout/{activity_main,dialog_debug_panel}.xml`、`themes.xml`、3 drawable、`strings.xml`、`assets/test.html`（手动 19~22）、`StatusLogTest` / `NavBarPolicyTest`；桥 12 方法契约 / `BridgeConfig` / `BridgeParams` / `JsResult` / `location/*` / `loader.js` **零改动**（`setTitle` 仅写入目标改为窗口导航栏）。
- **验证**：单测 **46/46**；`assembleDebug` 无警告（APK 7.7MB）；自动用例 12/12（真机 + 模拟器）；手动 13~22；导航栏四档 / 返回键 / `setTitle` / 总闸；面板 14 项；联调桥层 4/4；**AC-1~AC-26 26/26**；FATAL 0。WebView 占满：真机 2305/2400（状态栏 95）、模拟器容器 [0,63][1080,2337]。
- **运行时事实 / 沉淀**：① 该 WebView 对 JS 导航 `canGoBack()` 可能 false、`goBack()` no-op → 返回键改用后退列表 + `history.back()`（retro）；② API 35+ 强制 edge-to-edge → 根布局 `fitsSystemWindows`（retro）；③ 导航栏规则入 `AGENTS.md` 契约关键约定 8；④ 面板驱动 / ESC / 模拟器长驻会话入 `BUILD.md`。
- **待人工**：§5 AI 代码清单 5 项；UI 观感（面板按钮折两行 / FAB 形态）；联调首日 C 端真实链路复核；TBD-2 电信侧 `hideBar` / `h5Title` 口径。已裁决：UI 观感两项本次不改；K-5 / K-6 已沉淀（`domains/宿主容器与安全/窗口导航栏-hideBar-h5Title.md` + `retro/…material容器UI坑合集.md`）；已提交推送 `next`（范围仅 `jsbridge-android-demo/`）。
- **Phase6**：不适用（`runtime-smoke: none`）。

## 〇c、JSD-002 现状（2026-12-19，Phase5 收口·已提交推送 next·真机冒烟完成）

- **产物**：`requirements/JSD-002/` 下 PRD / 需求分析 / 开发方案 / REASONING / 进度.json / 编码完成报告 / 提测影响范围 / 联调清单 / 不支持能力清单 / assets（模拟器 17 张截图 + logcat）。
- **代码**（仅本仓改动）：
  - 双入口：`HomeActivity`（LAUNCHER）→ `MainActivity` 容器（`EXTRA_ENTRY`：① 自测页 / ② C 端联调登录页）；
  - 桥能力 12 项：`bridge/{BridgeConfig,BridgeParams,JsResult,AmapJsBridge}.kt`，统一 `errorMessage`，定位 v2 形态（`city:''` / `coordType` / `code`），`pushWindow` / `popWindow` 窗口语义；
  - 窗口栈与唤端拦截：`window/{BridgeWindow,WindowStack}.kt`（前缀拦截先于白名单、按窗口配置、根窗口默认前缀、异步唤端 / 自动关窗）；
  - 页面：`assets/{loader.js,test.html,pay-transit.html,bridge-demo.html}`；
  - 单测：`BridgeParamsTest`（12）/ `JsResultTest`（7）/ `CoordinateConverterTest`（6）。
- **验证**：`assembleDebug` ✅；`:app:testDebugUnitTest` 25/25 ✅；模拟器自测页自动用例 **12/12 PASS**，中转页唤端失败 / `[]` 不拦截 / 自动关窗（`tel:` 成功路径）/ `popWindow` 均通过；13~16 手动项（拨号 / 地图 / 分享 / 根窗口 `tel:`）均成功调起。
- **文档已同步**：`AGENTS.md`（12 项契约 / 窗口语义 / 白名单 / 目录 / 安全）、`ARCHITECTURE.md`、`README.md`、`BUILD.md`、`docs/domains/宿主容器与安全/*`、`docs/retro/*`。
- **模块内最小决策（已记录，待 Phase4 复核）**：D-16 DEBUG 虚拟主机 `demo.local`（契约要求 `pushWindow.url` 为 http/https）；`WindowStack.reset/dispose` 不触发关容器；`onDestroy` 释放全部 WebView；`tools/cdp-eval.ps1` 增 `-UrlMatch`；test-only `org.json`。
- **运行时事实**：WebView 会把 `loadUrl(url, headers)` 附加的自定义 `Referer` 精简为 origin（微信 H5 支付校验域名，预期满足，联调核实）；`shouldInterceptRequest` / `@JavascriptInterface` 在后台线程回调，UI 更新必须切主线程（已修复一次崩溃，见 retro）。
- **Phase4 / Phase5**：代码审查 critical 0、warning 3 已修复（销毁后回调守卫 / URL 宽松校验 / 定位 provider 异常兜底）；置信度高 15 / 低 0（阈值 0.8）；集成验收**有条件通过**（`JSD-002-研发报告.md`、`JSD-002-人工干预汇总.md`、`JSD-002-知识资产候选清单.md`）。
- **真机冒烟（2026-12-19 晚，Redmi K30）**：自测页 12/12、微信 / 支付宝唤端成功 + 自动关窗、`[]` 不拦截、拨号 / 分享 / 根窗口 `tel:`、联调链路（C 端登录 → 去办理 → entry → H5 首页，H5 内桥挂载 12 项、H5 自发调用定位）全部跑通；证据 `assets/device/`，报告 `JSD-002-冒烟执行报告.md`。
- **联调发现（转交 h5 仓）**：① H5 首页「返回」在无历史时走 `router.push`，未调 `closePage → popWindow`（v2 §5.3-3）；② H5 首页不展示定位城市文案（已调用 `getCurrentLocation` 但未用于首页）；③ C 端未拼接 `externalApp=fjdx`（H5 经桥握手降级可用，仍建议电信侧拼接）。
- **仍待人工**：全局规范 §5 AI 代码人工确认 5 项；UI 走查；TBD-1 支付中转域名补白。

## 一、JSD-001 现状（2026-11-28 Phase5 收口后）

- **Phase1~Phase5 全部完成**：PRD / 需求分析 / 开发方案 / REASONING / 进度.json / 编码完成报告 / 提测影响范围 / CodeReview 过程 / 模块置信度清单 / 人工干预汇总 / 研发报告 / 不支持能力清单 / 验证截图，产物齐备。
- **代码已落地并验证**：`jsbridge-android-demo/` 下为可编译可运行的 Android 工程（Kotlin，minSdk 24）；
  - 编译：`$env:GRADLE_USER_HOME="G:\gradle"; .\gradlew.bat :app:assembleDebug` ✅
  - 运行：模拟器 `Medium_Phone_API_36.1` 实测，内置自测页 11 个用例（SMOKE-01~11）全 PASS；
  - 证据：`requirements/JSD-001/assets/*.png`（含启动验证、冒烟、跨域加载、拨号盘截图）。
- **真机冒烟已完成**（2026-11-28 晚，Redmi K30 / Android 12 / MIUI）：15 个用例/场景全部达成预期，证据 `requirements/JSD-001/assets/device/`（11 张截图 + logcat），文档 `JSD-001-冒烟用例分诊表.md`、`JSD-001-冒烟执行报告.md`。
- **新增资产**：`assets/bridge-demo.html`（页面侧 `loadJSBridge(main)` 最小参考实现）、`app/src/test/.../CoordinateConverterTest.kt`（GCJ-02 数值验证 6/6）、`docs/BUILD.md`（构建环境与真机排查）、`tools/cdp-eval.ps1`（真机 CDP 驱动）。
- **已提交并推送到 `next` 分支**。
- **仍未完成（已显式登记，非遗漏）**：高德 SDK/key 接入、真机 GPS 境内定点路径（算法正确性已由单测覆盖）、高德侧真实联调、h5 侧 `loadJSBridge` 对齐（h5 仓 TASK-C08）。

## 二、已定决策（勿重开）

> JSD-004 新增（勿重开）：入口页「主次卡片」+ 可折叠说明；胶囊 FAB「调试」+ 数字未读；面板「头部 + 地址 / 定位 / 窗口 / 日志」四卡（「系统」拆为窗口 + 日志工具栏）；状态栏 surface + 深色图标、主色沿用 M3 默认；副标题前缀按栈深「根窗口 / 窗口 N」。详见 ``requirements/JSD-004/PRD.md`` 决策记录与 ``REASONING.md``。
> JSD-003 新增（勿重开）：导航栏五级规则与中旅 ``title`` / ``hideBar`` / ``h5Title`` 口径（PRD D9~D13）；返回键「可后退」用后退列表 + ``history.back()``；API 35+ ``fitsSystemWindows``；Material 1.14.0；日志 200 行 + 时间戳 + logcat 同步。详见 ``requirements/JSD-003/PRD.md`` 决策记录与 ``REASONING.md``。

1. **契约 = 方案 A**：`window.JSBridge.call(name, params, cb)`；回调必达；`JSBridgeKeys` 能力探测；loader.js 只定义 `window.loadJSBridge`，由**页面侧调用**完成挂载。
2. **方法集 = 5+1**：`getCurrentLocation` / `getSystemInfo` / `makePhoneCall` / `setClipboard` / `setTitle` / `popWindow`；**不做** tradePay / openShare / pushWindow / getAuthData / openMapNavigation / hideKeyboard（清单见 `不支持能力清单.md`）。
3. **坐标口径**：浮点度数、GCJ-02、≤6 位小数为上限非定长、**禁止 ×10⁶**；系统定位 WGS-84 必须转 GCJ-02。
4. **定位三档**：`LocationProvider` = AmapProvider（反射接入，SDK/key 未就绪时明确降级）/ SystemProvider（+转换）/ MockProvider（固定坐标）；**key 未就绪不阻塞**（AC-5）。
5. **通道与注入**：`addJavascriptInterface`（注册名 `__amapNative`）+ `onPageStarted` 注入 loader.js + `onPageFinished` **幂等兜底重注入**（消除注入竞态）。
6. **域名白名单**：`ts-h5.ourtour.com`、`callcenter-test.ctgbs.com`、`pre-hailing.amap.com`、`dache1.amap.com`、`uri.amap.com`、`file:///android_asset/`；`shouldOverrideUrlLoading` 拦截 + URL 输入框校验；只管页面加载不管 XHR。DEBUG 构建额外放行 `es.amap.com`（高德联调用，生产形态仍为六项）。
7. **超时口径**：定位原生 3.5s 先返回 `{error:"1"}`，JS 兜底 4.5s（沿用定位失败形态）；其他方法 JS 兜底 8s。
8. **工程口径**：落点 `jsbridge-android-demo/`；demo 非生产；高德 key 不入库；方案文档只留本仓。
9. **需求号**：JSD-001（局部编号）；owner=JohnieXu 单角色。

## 三、外部依赖（仍待人工推进）

| 项 | 说明 |
| --- | --- |
| 高德定位 SDK key | lbs.amap.com 个人开发者免费注册，包名 + debug 签名 SHA1 绑定；**未提交申请/未就绪** |
| 真机 | minSdk 24；本次仅模拟器验证，D05 真机链路未跑 |
| 我方 H5 测试地址 | `https://ts-h5.ourtour.com/` **实测可访问**（容器「我方H5」按钮） |
| 高德「环境能力测试」页 | DEBUG 构建已放行 `es.amap.com`，待联调打开 |
| h5 侧适配 | 真实我方 H5 页面**自身未调用 `loadJSBridge`**（实测 `bridge=undefined`）→ h5 仓 1004666 / TASK-C08 适配层 |
| 电信侧 | 方案 A 确认与真实实现对接，非本仓范围 |

## 四、下一步建议（按优先级）

0. ~~补 `CoordinateConverter` 境内偏移验证~~ → **已完成**（2026-11-28，JVM 单测 6/6，模块置信度 0.68 → 0.93）。
1. **h5 侧接入 `loadJSBridge(main)`**：真实我方 H5 实测 `bridge=undefined`，需 h5 仓 1004666 / TASK-C08 适配层落地后，再做跨端真机联调。
2. **申请高德 key** → 验证 `AmapLocationProvider` 反射路径与 GCJ-02 直出坐标。
3. **真机跑通链路**：ts-h5 → 中转页 → 高德域名（桥可用 + 定位无偏移）。
4. **h5 侧联调**：推动 TASK-C08 实现 `loadJSBridge(main)`，再做跨端真机验证。
5. **交付方式裁决**：给电信侧的打包/脱敏方式（当前产物**未**推送电信侧）。
6. **流程基建**：`TODO-001`（light preset）/ `TODO-002`（插件缓存路径误判，复核后可关闭）/ 建议补 `docs/review-standard.md`。

## 五、契约真源（仓外，引用不复制）

- `D:\Codex\worktrees\1004666-fjdx-wellness\h5-journey-monorepo\docs\requirements\1004666\电信APP能力接入方案-对外.md` §二/§四（方案 A 契约真源）
- 同目录 `thirdparty\高德用车JsBrdige技术文档.md`（loader.js 模板、setTitle/popWindow 契约）

## 六、环境事实（本机）

> 完整构建/真机排查说明见 `docs/BUILD.md`。

- `GRADLE_USER_HOME = G:\gradle`（**命令行构建必须显式设置**，否则退化到 C 盘重新下载 Gradle）
- Android SDK：`D:\Programs\Android\SDK`（adb/emulator 不在 PATH）；JDK 17 Temurin 在 PATH
- AVD：`Medium_Phone_API_36.1`、`Small_Phone`
- 质量门：`assembleDebug` + `:app:testDebugUnitTest` + 真机/模拟器冒烟
- 仓库默认分支 `next`；提交规范 Conventional Commits，scope 用 `jsbridge`

## 七、注意事项

1. 仓库存在**既有未提交改动**（`.mcp.json`、`lynx-android-demo/.../MainActivity.kt`、`lynx-demo/docs/requirements/LXD-001/*`、`lynx-windows-demo/` 等），**不属本需求**，提交时勿混入。
2. 本需求产物已入库，勿重复提交 `jsbridge-android-demo/app/build/`、`.gradle/`（已 gitignore）。