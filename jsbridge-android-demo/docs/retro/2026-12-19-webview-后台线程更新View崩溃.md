# WebView 后台线程回调直接更新 View 导致崩溃

> 需求：JSD-002 ｜ 日期：2026-12-19 ｜ 阶段：Phase3 自测轮 1 ｜ 严重度：崩溃（阻断）
> 关联：`docs/ARCHITECTURE.md`「关键约定」、`docs/domains/宿主容器与安全/唤端拦截-interceptUrls.md`「运行时事实」

## 现象

`pushWindow` 开窗回调返回 `{code:0}` 后，App 立即回到入口页；logcat：

```
E AndroidRuntime: FATAL EXCEPTION: main
android.view.ViewRootImpl$CalledFromWrongThreadException: Only the original thread that created a view hierarchy can touch its views. Expected: main Calling: ThreadPoolForeg
  at android.widget.TextView.setText(...)
  at io.github.joniexu.jsbridgedemo.MainActivity.appendStatus(MainActivity.kt:197)
  at io.github.joniexu.jsbridgedemo.window.BridgeWindow$2.shouldInterceptRequest(BridgeWindow.kt:115)
  at org.chromium.android_webview.AwContentsBackgroundThreadClient.shouldInterceptRequestFromNative(...)
```

## 根因

`WebViewClient.shouldInterceptRequest()` 运行在 **WebView 的后台线程池**（不是 UI 线程）。JSD-002 D-16 在该回调里把「虚拟主机命中 + 请求头」写入状态栏 `TextView`，触发 `CalledFromWrongThreadException`。`@JavascriptInterface` 方法同样运行在 JavaBridge 线程（JSD-001 已用 `mainHandler.post` 处理）。

## 修复

1. `MainActivity.appendStatus` 增加线程守卫：非主线程时 `runOnUiThread { appendStatus(message) }`（兜底所有调用方）。
2. `BridgeWindow.shouldInterceptRequest` 内的状态更新改为 `mainHandler.post { onStatus(...) }`（不在后台线程触碰任何 View）。

## 验证

- 修复后模拟器复跑：`pushWindow` 开窗 → 状态栏输出「虚拟主机命中：bridge-demo.html｜请求头=[…,Referer]｜Referer=…」，窗口栈 2，无崩溃；
- 自测页自动用例 12/12 PASS；`adb logcat -d -s AndroidRuntime:E` 无 FATAL。

## 规则沉淀

- **任何来自 WebView 回调（`shouldOverrideUrlLoading` 以外的 `shouldInterceptRequest`、`onLoadError` 等）或 `@JavascriptInterface` 的状态/UI 更新，必须切主线程**；推荐在状态汇聚点做统一线程守卫，而不是依赖每个调用方自觉。
- 已写入 `AGENTS.md` / `ARCHITECTURE.md`「关键约定」。