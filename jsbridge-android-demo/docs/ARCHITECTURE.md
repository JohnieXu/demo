# jsbridge-android-demo 系统架构

> owner: JohnieXu
> updated: 2026-11-28
> related: AGENTS.md, docs/domains/
>
> 注：core 模板本应由 stack overlay 注入栈特化内容；当前无 `native` overlay（overlay 二期提供），
> 本文件按 core 占位骨架 + JSD-001 开发方案手工填充，内容以实际代码为准。

## 项目概述

电信 APP JSBridge 联调 Demo 的 Android 宿主：用最小可运行的原生 WebView 容器承载 `window.JSBridge`（方案 A 契约），
让电信 APP 真实实现就绪前，我方 H5 与高德打车 H5 能先行完成桥链路联调验证，并产出可参考的实现。

## 技术栈

- 平台：Android 原生（minSdk 24 / targetSdk 36 / compileSdk 36）
- 语言：Kotlin 2.0.21，JVM target 11，JDK 17 构建
- 构建：AGP 8.13.1 + Gradle 8.13（wrapper），无三方依赖
- 测试/验证：内置自测页（`assets/test.html`）+ 模拟器实机验证，无自动化测试框架

## 目录职责

```
app/src/main/java/io/github/joniexu/jsbridgedemo/
  MainActivity.kt              # WebView 容器：地址栏、加载、白名单拦截、loader.js 注入、权限申请
  bridge/
    AmapJsBridge.kt            # @JavascriptInterface 原生通道（6 方法），结果统一回传 JS
    JsResult.kt                # 回调结果封装：error 字段 + 数据载荷
  location/
    LocationProvider.kt        # 定位三档抽象（接口 + 结果模型）
    SystemLocationProvider.kt  # 系统 LocationManager 定位 + WGS84→GCJ02 转换
    MockLocationProvider.kt    # 固定坐标兜底（无权限/无定位源时）
    CoordinateConverter.kt     # WGS84→GCJ02 公开算法实现
app/src/main/assets/
  loader.js                    # JS 门面：loadJSBridge / JSBridge / JSBridgeKeys
  test.html                    # 内置自测页
docs/                          # 需求档案、架构、业务域、复盘
```

## 架构拓扑

```mermaid
graph TD
  P[H5 页面 / 内置自测页] -->|window.JSBridge.call| L[loader.js 门面]
  L -->|__amapNative.method id, paramsJson| B[AmapJsBridge @JavascriptInterface]
  B -->|主线程| R[能力实现: 定位/拨号/剪贴板/标题/关闭]
  R -->|evaluateJavascript| C[window.__jsbCallbacks id]
  C -->|resultJson| P
  M[MainActivity WebView] -->|onPageStarted 注入| L
  M -->|shouldOverrideUrlLoading| W[域名白名单校验]
```

## 外部依赖

- 接口域：无后端接口（本工程为纯本地联调工具，JSD-001 Phase2 已豁免后端开发方案）。
- SDK/端能力：Android `WebView`（`addJavascriptInterface`）、`LocationManager`、`ClipboardManager`、`Intent.ACTION_DIAL`。
- 高德定位 SDK：**未接入**（key 未就绪；`LocationProvider` 预留 AmapProvider 档位，当前实现 System/Mock 两档）。

## 质量门命令

```powershell
# 编译（唯一硬门禁）
$env:GRADLE_USER_HOME = "G:\gradle"; .\gradlew.bat :app:assembleDebug
# 冒烟：安装 + 拉起 + 内置自测页逐项验证（runtime-smoke: none，无自动化执行器）
```

## 关键约定

- `loader.js` 只定义 `window.loadJSBridge`，**由页面侧调用**完成 `window.JSBridge` 挂载；原生侧不在注入末尾补调。
- 原生通道方法集固定 5+1，新增 `@JavascriptInterface` 必须同步更新 `AGENTS.md` 与 `开发方案.md`。
- 坐标回传统一 GCJ-02 浮点度数，禁止 ×10⁶。
- 回调必达：任何分支（成功/失败/超时/取消）都必须回调一次。
- 非白名单域名在 `shouldOverrideUrlLoading` 阶段拦截并提示，XHR 不做拦截。