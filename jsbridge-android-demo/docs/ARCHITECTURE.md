# jsbridge-android-demo 系统架构

> owner: JohnieXu
> updated: 2026-12-31（JSD-005：v3 两项系统栏能力 + 容器形态 A/B）
> related: AGENTS.md, docs/domains/
>
> 注：core 模板本应由 stack overlay 注入栈特化内容；当前无 `native` overlay（overlay 二期提供），
> 本文件按 core 占位骨架 + JSD-001 / JSD-002 开发方案手工填充，内容以实际代码为准。

## 项目概述

电信 APP JSBridge 联调 Demo 的 Android 宿主：用最小可运行的原生 WebView 容器承载 `window.JSBridge`（方案 A 契约），
让电信 APP 真实实现就绪前，我方 H5 与高德打车 H5 能先行完成桥链路联调验证，并产出可参考的实现。

JSD-002 起提供**两套入口**（共用同一容器与 14 项桥能力，JSD-005 增 v3 两项）：① JSBridge 能力自测（内置自测页）；② 电信 H5 联调（C 端登录 → 去办理 → 我方 entry 真实链路）。
支持**多窗口栈**（`pushWindow` / `popWindow` / `closeWhenLaunch`）与 **scheme 唤端拦截**（`interceptUrls`），用于验证 H5 支付的窗口语义。

## 技术栈

- 平台：Android 原生（minSdk 24 / targetSdk 36 / compileSdk 36）
- 语言：Kotlin 2.0.21，JVM target 11，JDK 17 构建
- 构建：AGP 8.13.1 + Gradle 8.13（wrapper），UI 层依赖 AndroidX Material 1.14.0（传递 appcompat 1.7.0 / core 1.16.0；桥能力层仍全为 framework API）；单测 classpath 含 `org.json`（test-only）
- 测试/验证：JVM 单测（`BridgeParamsTest` / `JsResultTest` / `CoordinateConverterTest`）+ 内置自测页（自动 01~12 / 手动 13~18）+ 支付中转模拟页 + 联调清单；模拟器 / 真机实机验证，无自动化 UI 测试框架

## 目录职责

```
app/src/main/java/io/github/joniexu/jsbridgedemo/
  HomeActivity.kt          # LAUNCHER：入口选择「主次卡片」（① 自测 / ② 联调，各带描述与标签）+ 可折叠联调说明卡（凭据不入库；JSD-004）
  MainActivity.kt          # 容器：全屏窗口栈宿主 + 胶囊 FAB「调试」（数字未读）+ BottomSheet 调试面板（头部「返回入口」+ 地址 / 定位 / 窗口 / 日志四卡；JSD-004）；返回键；onDestroy 释放
  log/StatusLog.kt         # 调试日志：环形 200 行 + 时间戳 + 未读 + 同步 logcat（JSD-003）
  ui/UrlDisplay.kt         # 面板副标题 URL 简写：去协议 / asset 前缀缩写 / 去尾斜杠（纯 Kotlin，JVM 单测；JSD-004）
  bridge/
    BridgeConfig.kt        # 契约常量：14 方法集（v2 四 + v1 八 + v3 两）、默认唤端前缀、白名单、DEBUG 虚拟主机、入口 URL
    BridgeParams.kt        # 入参解析（纯 Kotlin + org.json）：pushWindow / number / string / map / share
    JsResult.kt            # 回调载荷：统一 errorMessage；定位 v2 形态；systemInfo / appName / authData
    AmapJsBridge.kt        # 14 个 @JavascriptInterface（每窗口一个实例）；回调回发起窗口；UI 切主线程
  window/
    NavBarPolicy.kt        # pushWindow 导航栏规则（纯函数，JVM 单测）：总闸 → hideBar=1 → title → h5Title=1 → 无栏
    BridgeWindow.kt        # 窗口 = rootView(MaterialToolbar 可选 + WebView) + 专属桥实例 + InterceptPolicy；注入；导航拦截四段顺序；DEBUG 虚拟主机
    WindowStack.kt         # 窗口栈：pushRoot / push / pop(notifyEmpty) / onBackPressed / reset / dispose；导航栏总闸 masterNavBarEnabled
    SystemBarController.kt # 系统栏宿主控制器（JSD-005）：容器形态 A/B 开关（insets 消费 / 透传）+ 高度 px→dp 换算 + 状态栏样式切换
  location/
    LocationProvider.kt    # 定位三档抽象（Success 增 city 默认空串）
    SystemLocationProvider.kt / MockLocationProvider.kt / AmapLocationProvider.kt / CoordinateConverter.kt
app/src/main/assets/
  loader.js                # JS 门面：loadJSBridge / JSBridge / JSBridgeKeys（14 项）、errorMessage、超时兜底
  test.html                # 自测页：自动 01~12 + 23~25；手动 13~27；v3 自绘导航 + env() 一致性核对（JSD-005）
  pay-transit.html         # 支付中转模拟页：唤微信 / 唤支付宝 / 普通跳转 / popWindow
  bridge-demo.html         # 页面侧 loadJSBridge 最小参考实现（v2）
app/src/test/.../bridge/   # BridgeParamsTest（12）/ JsResultTest（7）；location/CoordinateConverterTest（6）
tools/cdp-eval.ps1         # WebView CDP 求值助手（-UrlMatch 按 URL 选窗口）
docs/                      # 需求档案、架构、业务域、复盘
```

## 架构拓扑

```mermaid
graph TD
  H[HomeActivity 入口选择：主次卡片] -->|EXTRA_ENTRY| M[MainActivity 容器：胶囊 FAB + 面板]
  M --> S[WindowStack]
  S --> W1[BridgeWindow 根窗口: WebView + AmapJsBridge + 默认前缀]
  S -->|pushWindow| W2[BridgeWindow 新窗口: 拦截策略按入参]
  W1 -->|onPageStarted/Finished 注入| L[loader.js 门面]
  W2 --> L
  L -->|__amapNative.method id, paramsJson| B[AmapJsBridge @JavascriptInterface]
  B -->|能力实现| R[定位三档 / 拨号 / 剪贴板 / 标题 / 键盘 / 地图 / 分享 / 设备信息 / 窗口栈]
  B -->|evaluateJavascript __jsbCallbacks id| P[发起窗口页面]
  W2 -->|shouldOverrideUrlLoading: 前缀 → 白名单 → 其他 scheme| X[系统唤端 / 放行 / 拦截]
  X -->|唤端成功 + closeWhenLaunch| S
```

## 双入口

| 入口 | `EXTRA_ENTRY` | 默认 URL | 用途 |
| --- | --- | --- | --- |
| ① JSBridge 能力自测 | `self_test` | `file:///android_asset/test.html` | 逐项验证 14 项桥能力与窗口语义 |
| ② 电信 H5 联调 | `telecom_h5` | `http://101.132.149.149:9000/fjwelfare/#/login` | C 端登录 → 「疗休养（中旅）」去办理 → 我方 entry 真实链路 |

两入口共用容器配置（能力集 / 白名单 / 定位档位）。C 端账号密码不入库，由人工输入。

## 窗口栈与导航拦截

- 一个窗口 = `rootView`（`MaterialToolbar`(可选) + `WebView`）+ 绑定该 WebView 的 `AmapJsBridge` 实例 + `InterceptPolicy(prefixes, closeWhenLaunch)`；回调天然回到发起窗口；`WindowStack` 以 `rootView` 为单位 add / remove。
- 根窗口挂默认前缀 `["alipay","weixin","sms","tel"]`、`closeWhenLaunch=false`（容器级 `tel:` 等放行）；`pushWindow` 窗口按入参。
- 导航拦截顺序（每窗口、仅主框架）：① 命中前缀 → 取消加载 + 异步唤端；② http/https → 白名单；③ 其他 scheme → 拦截记录。**前缀必须先于白名单**（scheme 无 host，否则被白名单先吞）。
- 唤端成功且 `closeWhenLaunch=true` → 异步关闭本窗口一次（`autoClosed` 标志）；未安装 → Toast 并保留窗口。
- 返回键（调试面板打开 → 先关面板）：top 后退列表 `copyBackForwardList().currentIndex > 0` → 页面侧 `history.back()`（真机实测 `canGoBack()` / `goBack()` 对 JS 触发的导航不可靠，JSD-003 U04）；栈 >1 → 弹栈；否则关闭容器。`popWindow` 直接关闭发起窗口；根窗口 → 关闭容器回入口页。导航栏返回键与系统返回键同逻辑。
- 窗口导航栏（JSD-003）：根窗口永不建栏；`pushWindow` 窗口按 `NavBarPolicy` 五级规则（面板总闸 → `hideBar=1` → `title` → `h5Title=1` → 无栏）决定是否建 `MaterialToolbar`（仅返回键 + 标题）；`h5Title=1` 持续跟随网页标题；`setTitle` 更新发起窗口的栏标题，无栏仅记日志。总闸由调试面板开关写入 `WindowStack.masterNavBarEnabled`，仅影响之后新开窗口。规则与中旅口径对照详见 `docs/domains/宿主容器与安全/窗口导航栏-hideBar-h5Title.md`。
- 程序化 `loadUrl()` 不经 `shouldOverrideUrlLoading`，故 `pushWindow.url` 在开窗前单独校验白名单。

## 契约方法集（14 项）

| 方法 | 来源 | 入参 | 回调 |
| --- | --- | --- | --- |
| `makePhoneCall` | v2 §4.1 | `{ number }` 或裸字符串 | `{ code, errorMessage }` |
| `getCurrentLocation` | v2 §4.2 | `{}` | `{ error, longitude, latitude, city:'', coordType:'gcj02', code, errorMessage }` |
| `pushWindow` | v2 §4.3 | `{ url, title?, headers?, interceptUrls?, closeWhenLaunch? }` | 开窗即回 `{ code, errorMessage }` |
| `popWindow` | v2 §4.4 | 无 | 无需回调（传入 cb 时回 `{ code:0 }` 再关窗） |
| `setClipboard` | v1 §4.3 | `{ text }` | `{ code, errorMessage }` |
| `hideKeyboard` | v1 §4.4 | 无 | `{ code, errorMessage }` |
| `openMapNavigation` | v1 §4.5 | `{ name?, latitude, longitude, coordType? }` | `{ code, errorMessage }` |
| `getSystemInfo` | v1 §4.7 | 无（两参 / 三参兼容） | `{ deviceId, appVersion, systemVersion, model, code, errorMessage }` |
| `getAppName` | v1 §4.8 | 无 | `{ code, errorMessage, data:{ appName:'fjdx' } }` |
| `setTitle` | v1 §4.10.1 | `{ title }` | `{ code, errorMessage }` |
| `openShare` | v1 §4.10.4 | `{ message, title?, actionUrl, icon? }` | `{ code, errorMessage }` |
| `getAuthData` | v1 §4.10.6 | 无 | `{ authData:'demo-auth-data', code, errorMessage }`（demo 级） |
| `getSystemBarHeight` | v3 §4.5（JSD-005） | 无（三参 / 两参兼容） | `{ statusBarHeight, bottomSafeAreaHeight, code, errorMessage }`；CSS 像素（dp），非沉浸形态恒 0 |
| `setSystemBarStyle` | v3 §4.6（JSD-005） | `{ dark: boolean }` | `{ code, errorMessage }`；dark=true → 状态栏浅色图标；缺 / 非 boolean 回 -3 |

未实现 / 未知方法（含 v1 `pay`、高德 `tradePay`）→ `{ code:-1, errorMessage:'method not implemented' }`，不进 `JSBridgeKeys`。

## DEBUG 虚拟主机（JSD-002 D-16）

契约要求 `pushWindow.url` 为 http/https，assets 的 `file://` 不能作为开窗目标。DEBUG 构建用 `shouldInterceptRequest` 把 `https://demo.local/<asset>` 映射到 `test.html` / `pay-transit.html` / `bridge-demo.html`（白名单 `BridgeConfig.VIRTUAL_ASSETS`），并记录真实请求头（`headers` 透传证据，脱敏：只记 key 与 `Referer`）。`demo.local` 仅在 `DEBUG_ONLY_HOSTS`，非 DEBUG 不可达。

## 外部依赖

- 接口域：无后端接口（纯本地联调工具，Phase2 已豁免后端开发方案）。
- SDK/端能力：Android `WebView`（`addJavascriptInterface` / `shouldInterceptRequest`）、`LocationManager`、`ClipboardManager`、`Intent.ACTION_DIAL` / `ACTION_VIEW` / `ACTION_SEND`、`WindowInsetsController`。
- 高德定位 SDK：**未接入**（`AmapLocationProvider` 反射预留，SDK/key 未就绪时明确降级）。
- 契约文档（仓外）：h5-journey-monorepo《电信APP能力接入方案-对外v2.md》（基准）、《…-对外v1.md》（扩展方法）、《高德用车JsBrdige技术文档》。

## 质量门命令

```powershell
# 编译 + 单测（唯一硬门禁）
$env:GRADLE_USER_HOME = "G:\gradle"; .\gradlew.bat :app:assembleDebug :app:testDebugUnitTest

# 安装与启动（LAUNCHER 为 HomeActivity）
& "D:\Programs\Android\SDK\platform-tools\adb.exe" install -r app\build\outputs\apk\debug\app-debug.apk
& "D:\Programs\Android\SDK\platform-tools\adb.exe" shell am start -n io.github.joniexu.jsbridgedemo/.HomeActivity

# 冒烟：入口页 → ① 自测页「一键跑全部自动用例」+ 中转页唤端 / popWindow；② 联调入口按《JSD-002-联调清单.md》；调试能力经胶囊 FAB「调试」→ 调试面板（头部「返回入口」+ 地址 / 定位 / 窗口 / 日志四卡）
# WebView 占满测量（JSD-003 AC-1）：MIUI 上 uiautomator dump 对本 app 不可用 → CDP 读 window.innerHeight × devicePixelRatio 对比 adb shell wm size（减状态栏 insets）；模拟器另补 dump
```

> 模拟器截图须带窗口（`-WindowStyle Hidden` 可用）；`-no-window` 无头模式下 `screencap` 为全黑。

## 关键约定

- `loader.js` 只定义 `window.loadJSBridge`，**由页面侧调用**完成 `window.JSBridge` 挂载；原生侧每窗口每文档注入。
- 方法集固定 14 项；新增 `@JavascriptInterface` 必须同步更新 `AGENTS.md` 与开发方案。
- 坐标回传统一 GCJ-02 浮点度数，禁止 ×10⁶；`city` 本次固定空串（JSD-002 D4）。
- 回调必达且只达一次；统一键 `errorMessage`（`code` 0 / -1 / -2 / -3）。
- `@JavascriptInterface` 与 `shouldInterceptRequest` 均在后台线程回调，任何 UI 更新必须切主线程（见 `docs/retro/`）。
- 非白名单域名在主框架导航阶段拦截并提示，`pushWindow.url` 开窗前校验，XHR 不做拦截。
- Android 15+（API 35+，targetSdk 36）强制 edge-to-edge：入口页根布局 `fitsSystemWindows="true"`；容器页（JSD-005 起）改由 `SystemBarController` 按形态落位——A 非沉浸（默认）＝insets 以 padding 落位并消费（等价 JSD-003 行为，实测见 `requirements/JSD-003/assets/device/ac1-measurement.md`）；B 沉浸＝padding 清零 + insets 透传（WebView 内 `env(safe-area-inset-*)` 与系统一致，`getSystemBarHeight` 返回真实值）。
- 状态栏（JSD-004）：`AppTheme` 设 `android:statusBarColor="?attr/colorSurface"` + `android:windowLightStatusBar="true"`，两页状态栏与页面 surface 同色、深色图标（JSD-003 的紫色来自 Material3 Light 继承链 `colorPrimaryDark = colorPrimary`）；主色沿用 M3 默认，不自定义 token、零新增依赖。
- 状态栏样式（JSD-005，v3 §4.6）：`setSystemBarStyle` 经 `WindowCompat.getInsetsController` 切换 `isAppearanceLightStatusBars`（dark=true → 浅色图标）；沉浸形态 B 下 `SystemBarController` 同时临时置透明状态栏（API 35 前生效；API 35+ 系统忽略该值），切回 A 形态恢复 surface 色。
