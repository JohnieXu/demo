# 复盘索引（docs/retro）

> 一坑一档：坑的现象在 retro，正确规则在 `docs/domains/` 与 `AGENTS.md`。

| 日期 | 文档 | 一句话 |
| --- | --- | --- |
| 2026-12-19 | [WebView 后台线程回调直接更新 View 导致崩溃](./2026-12-19-webview-后台线程更新View崩溃.md) | `shouldInterceptRequest` / `@JavascriptInterface` 在后台线程，UI 更新必须切主线程 |