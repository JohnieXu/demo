# JSD-001 PRD：电信 APP JSBridge 联调 Demo（Android）

> 需求号：JSD-001（JSBridge Android Demo，个人 demo 仓局部编号）
> 来源：1004666 福建电信疗休养专区 — 用车链路（高德打车 H5）宿主能力联调需要
> 创建：2026-11-28（方案评审通过后补录，作为 unsop Phase1 输入）

## 一、背景

福建电信 APP 将以 WebView 承载我方疗休养专区 H5 与高德打车 H5，并按方案 A 统一注入 `window.JSBridge`（协议形态对齐高德打车 JSBridge 契约）。电信 APP 实现就绪前，我方需要：

1. 一个最小 Android 宿主工程，真实验证我方 H5 对 `window.JSBridge` 的调用链路（含跳转高德域名后的注入存活）；
2. 一份可参考的最小实现（loader.js 填充范例 + 原生通道范例），供电信侧对接参考。

## 二、目标

- 单 Activity + WebView 容器，可加载我方 H5 测试地址与高德环境能力测试页；
- 按方案 A 契约注入统一 `window.JSBridge`（每次页面加载注入、覆盖跳转后新文档）；
- 实现 5+1 个方法：`getCurrentLocation` / `getSystemInfo` / `makePhoneCall` / `setClipboard` / `setTitle` / `popWindow`；
- JS 门面回调登记（id 登记表），回调必达；
- 定位提供者三档抽象（高德 SDK / 系统定位+坐标转换 / mock），key 未就绪不阻塞；
- 内置自测页，逐项验证调用与回调。

## 三、范围

**做**：WebView 容器 + URL 输入 + 域名白名单；`addJavascriptInterface` 原生通道；`onPageStarted` 每次加载注入 loader.js；5+1 方法；定位三档；内置 test.html 自测页。

**不做**：`tradePay` / `openShare` / `pushWindow` / `getAuthData` / `openMapNavigation` / `hideKeyboard`；iOS；生产混淆/加固/发布；支付真实联调。

## 四、验收标准

| # | 验收标准 |
| --- | --- |
| AC-1 | demo 可加载我方 H5 测试地址与高德测试页，非白名单域名被拦截 |
| AC-2 | 6 方法经 `window.JSBridge.call` 可调，回调必达（成功/取消/未实现三类场景正确） |
| AC-3 | 页面侧调用 `loadJSBridge` 后 `window.JSBridge` 可用，`JSBridgeKeys` 含已实现方法 |
| AC-4 | 跳转高德域名后 `window.JSBridge` 仍可用（每次加载注入生效），定位返回 GCJ-02 浮点度数（≤6 位小数、禁止 ×10⁶） |
| AC-5 | 高德 key 未配置时 mock/系统定位可跑通桥链路 |
| AC-6 | 内置自测页逐项展示调用结果；输出不支持能力清单 |

## 五、约束

- 工程落点：`D:\Projects\johniexu-demo\jsbridge-android-demo\`（个人 demo 集合仓子目录）；
- 契约真源：《电信APP能力接入方案-对外.md》§二/§四 + 《高德用车JsBrdige技术文档》（h5-journey-monorepo `docs/requirements/1004666/`）；
- demo 非生产代码；高德 key 使用个人开发者免费 key，不入库、不用于生产。