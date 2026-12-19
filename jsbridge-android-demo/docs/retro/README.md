# 复盘索引（docs/retro）

> 一坑一档：坑的现象在 retro，正确规则在 `docs/domains/` 与 `AGENTS.md`。

| 日期 | 文档 | 一句话 |
| --- | --- | --- |
| 2026-12-19 | [WebView 后台线程回调直接更新 View 导致崩溃](./2026-12-19-webview-后台线程更新View崩溃.md) | `shouldInterceptRequest` / `@JavascriptInterface` 在后台线程，UI 更新必须切主线程 |
| 2026-12-19 | [WebView 返回键：canGoBack / goBack 对 JS 导航不可靠](./2026-12-19-webview-返回键canGoBack不可靠改用history.back.md) | 「可后退」用 `copyBackForwardList().currentIndex > 0`，后退用页面侧 `history.back()`（JSD-003） |
| 2026-12-19 | [Android 15+ 强制 edge-to-edge](./2026-12-19-api35-edge-to-edge强制需fitsSystemWindows.md) | targetSdk 35+ 内容压到状态栏下，根布局加 `fitsSystemWindows`；API 35+ 模拟器 dump 复核（JSD-003） |
| 2026-12-19 | [Material 容器 UI 坑合集](./2026-12-19-material容器UI坑合集.md) | `addView` 默认 WRAP_CONTENT / `onItemSelected` 异步派发 / FAB elevation Z 序 / BottomSheet 响应 ESC（JSD-003）；嵌套滚动用 NestedScrollView / 可选中文本吞拖动 / 开面板不弹键盘（JSD-004） |
| 2026-12-19 | [BottomSheet 内 NestedScrollView：内层 fullScroll 取焦点顶出面板头部](./2026-12-19-bottomsheet-nestedscrollview-焦点滚动顶出头部.md) | 内层 `ScrollView.fullScroll` 把焦点交给可选中文本 → 外层 `scrollToChild` 在 sheet 未展开时滚偏；改用 `scrollTo`；面板类 UI 须在 `Small_Phone` 走查（JSD-004） |
