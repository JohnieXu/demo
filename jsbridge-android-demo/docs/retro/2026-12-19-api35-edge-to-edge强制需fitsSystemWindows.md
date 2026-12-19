# Android 15+ 强制 edge-to-edge：WebView 延伸到状态栏下

> 需求：JSD-003 ｜ 日期：2026-12-19 ｜ 阶段：Phase3 U07 模拟器冒烟 ｜ 严重度：需求偏差（违反「不做沉浸式 / WebView 在状态栏下」）
> 关联：`docs/ARCHITECTURE.md`「关键约定」、`requirements/JSD-003/assets/device/ac1-measurement.md`

## 现象

真机（Android 12）WebView 测得 2305/2400（余 95px 状态栏）正确；换到模拟器 API 36（targetSdk 36）`windowContainer=[0,0][1080,2400]`、`innerHeight×dpr=2399`，WebView 顶到屏幕顶部、内容压在状态栏图标下。

## 根因

Android 15（API 35）起对 targetSdk ≥ 35 的应用**强制 edge-to-edge**，系统不再为内容预留状态栏 / 导航栏；真机 Android 12 无此强制，所以真机先行验证没有暴露。

## 正确规则

- 根布局显式 `android:fitsSystemWindows="true"`（容器页与入口页），由系统按 insets 留出状态栏 / 导航栏；旧系统无副作用。
- 「WebView 占满可用区域」必须在 **API 35+ 模拟器**上用 `uiautomator dump` 复核容器 bounds（上沿 = 状态栏高度、下沿 = 屏幕 − 导航栏），真机 CDP 测量作为补充。
- 修复后复测：容器 `[0,63][1080,2337]`，WebView 2273px。

## 验证

`assets/emulator-ui-dump.xml`、`assets/emulator-01-fullscreen-fab.png`；`ac1-measurement.md`。