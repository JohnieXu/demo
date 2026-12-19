# JSD-003 AC-1 测量记录：WebView 占满 Activity 可用区域

> 测量日期：2026-12-19 ｜ 口径：PRD AC-1 / 开发方案 §11（MIUI `uiautomator dump` 对本 app 返回 `null root node`，真机用 CDP；模拟器用 dump 交叉验证）

| 环境 | 屏幕 | WebView（CSS × dpr = 物理） | 系统栏 | 容器 bounds（dump） | 结论 |
| --- | --- | --- | --- | --- | --- |
| 真机 Redmi K30（Android 12 / MIUI） | 1080×2400 @440dpi（dpr 2.75） | `innerHeight 838 × 2.75 = 2305px` | 状态栏 ≈ 95px（MIUI）；全面屏手势无导航栏 | 不可用（dump 不可用） | 2305 + 95 = 2400 → **占可用区域 100%** |
| 模拟器 Medium_Phone_API_36.1（API 36） | 1080×2400 @420dpi（dpr 2.625） | `innerHeight 866 × 2.625 = 2273px` | 状态栏 63px；导航栏 63px | `windowContainer=[0,63][1080,2337]`；WebView bounds 同 | 63 + 2273 + 63 = 2400 → **占可用区域 100%**（上沿 = 状态栏下沿，下沿 = 导航栏上沿） |

- 基线（改造前）：JSD-002 截图估算 WebView 高度约占可用区域 78%（顶部常驻三块调试区）。
- 模拟器首轮（未加 `fitsSystemWindows`）测得 2399px：API 35+ 强制 edge-to-edge 使 WebView 延伸到状态栏之下，违反 PRD「不做沉浸式」→ 两页根布局加 `fitsSystemWindows="true"` 后复测 2273px（见冒烟执行报告 §4）。
- 证据：`device/phase3-u05-01-fullscreen-fab.png`、`emulator-01-fullscreen-fab.png`、`emulator-ui-dump.xml`。