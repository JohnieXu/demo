# JSD-005 PRD：对外方案 v3 新增能力接入（getSystemBarHeight / setSystemBarStyle + 容器形态 A/B）

## 文档信息

- 状态：**已执行**（用户单轮全链路授权：实现 → 冒烟 → 提交推送；本 PRD 为事后归档的 Phase1 输入记录）
- 负责人：JohnieXu（单角色：负责人 + 研发）
- 创建 / 更新：2026-12-31
- 需求来源：**用户指令**（2026-12-31）——「jsbridge-android-demo 项目是对福建电信 App 嵌入 H5 的 JS Bridge 对外方案的 demo 验证。最新的对外方案 v3 里加了几项新能力，按文档在 demo 项目里实现，完成后用本机 Android Studio 冒烟验证，自动冒烟完成后直接提交代码并推送，改动只在 demo 项目下，h5-journey-monorepo 只读不改」
- 契约真源（仓外，只引用不复制）：`h5-journey-monorepo`《电信APP能力接入方案-对外v3.md》（**origin/master 最新**，`docs/requirements/1004666/`）

## 背景

对外方案 v3（2026-12-23 定稿）在 v2 基础上新增（§九 变更摘要）：

| # | 变更 | 位置 |
| --- | --- | --- |
| 1 | 导航栏形态定稿：H5 自绘，电信 WebView 不展示原生导航栏 | §5.3-1 |
| 2 | **新增能力 `getSystemBarHeight`**（状态栏 / 底部安全区高度；沉浸式 WebView 下必须） | §三 #5、§4.5 |
| 3 | **新增能力 `setSystemBarStyle`**（状态栏文字 / 图标明暗；可选） | §三 #6、§4.6 |
| 4 | 新增容器约定「WebView 沉浸式与安全区」（A 非沉浸 / B 沉浸二选一） | §5.3-6 |
| 5 | 返回 / 关闭口径补充「H5 自绘导航返回按钮」行为 | §5.3-3 |

demo 现状（JSD-004 基线）：桥方法 12 项（v2 四 + v1 八），容器为 XML `fitsSystemWindows` 非沉浸形态，无系统栏相关能力；两项 v3 新方法未实现（不在 `JSBridgeKeys`）。

## 目标

1. **实现 v3 两项新桥能力**（宿主侧参考实现，可被电信侧照抄）：
   - `getSystemBarHeight`：返回 `{ statusBarHeight, bottomSafeAreaHeight, code, errorMessage }`，CSS 像素（dp），三参 / 两参兼容，数值与 WebView 内 CSS `env(safe-area-inset-*)` 一致；
   - `setSystemBarStyle`：`{ dark: boolean }`，dark=true → 状态栏浅色图标；缺 / 非 boolean 回 -3。
2. **容器形态 A/B 可切换**（§5.3-6 二选一，demo 两种均演示）：默认 A 非沉浸（零回归）；调试面板「沉浸式」开关切 B 沉浸（真实值 + 全屏内容）。
3. **自测页覆盖新用例**：自动 23~25（契约形态 / CSS 一致性 / 参数校验）+ 手动 26~27（形态切换 / 状态栏明暗）；页面按 v3 §5.3-1 增加 H5 自绘导航（桥值顶部避让 + §5.3-3 返回语义）。
4. **质量门全过**：`assembleDebug` + `:app:testDebugUnitTest` + 模拟器自动冒烟（Android Studio 本机工具链），结论与截图落 `assets/`。

## 非目标

- 不改动 v2 四项必须能力、v1 八项扩展的任何行为（v3 §九：v2 已定内容 v3 未改动）；
- 不接入 v1 `pay` / 高德 `tradePay`（沿用 `method not implemented`）；
- 不引入高德 SDK / 新三方依赖（`SystemBarController` 仅用 androidx core 兼容 API，Material 传递依赖内）；
- 不修改 `h5-journey-monorepo`（只读契约源）与本仓其他子项目；
- 沉浸形态不做持久化（会话级，与「导航栏总闸」同口径）。

## 验收标准（AC）

| # | AC | 验证方式 |
| --- | --- | --- |
| AC-1 | `JSBridgeKeys` 含 14 项（12 + `getSystemBarHeight` + `setSystemBarStyle`），无多余泄漏 | 自动用例 01 |
| AC-2 | 形态 A：`getSystemBarHeight` 回 `{code:0, statusBarHeight:0, bottomSafeAreaHeight:0}`，三参 / 两参一致 | 自动用例 23 |
| AC-3 | 形态 B：回真实值（>0），且与 CSS `env(safe-area-inset-top/bottom)` 差 ≤ 1px（§4.5 一致性） | 自动用例 24 + 截图像素 |
| AC-4 | `setSystemBarStyle`：true / false 回 code 0；缺 dark / 非 boolean 回 -3 + errorMessage | 自动用例 25 |
| AC-5 | 状态栏图标明暗随 dark 值切换（dark=true 浅色图标 / false 深色图标），多次调用以最后一次为准 | 手动用例 27 + 截图像素统计 |
| AC-6 | 调试面板「沉浸式」开关：A↔B 切换立即生效；A 形态布局与 JSD-004 基线像素等价（状态栏 / 底部区域为 surface 色） | 手动用例 26 + 截图像素 |
| AC-7 | 自测页 H5 自绘导航：桥值顶部避让（B 形态 24px）；返回按钮遵循 §5.3-3（首页面 popWindow 关容器） | 页面日志 + UI dump |
| AC-8 | B 形态下 `pushWindow` 有栏窗口：原生工具栏避让状态栏（返回键区不被状态栏图标压盖） | 截图像素（pay-transit 有栏窗） |
| AC-9 | 回归：自动用例 01~12 在 A / B 两形态全部通过；A→B→A 循环后布局恢复 | 自动用例 + 截图 |
| AC-10 | 编译 + 单测通过（新增 6 个 JVM 单测：systemBarStyle 解析 4 + systemBarHeight 形态 2） | Gradle 任务 |
| AC-11 | 全程无 FATAL / ANR | logcat |

## 关键决策（D）

| # | 决策 | 依据 |
| --- | --- | --- |
| D-1 | 容器形态默认 A（非沉浸），调试面板开关切 B | §5.3-6 推荐形态为 A（零桥依赖）；demo 需验证 B 才有意义 → 双形态演示；默认 A 保证 JSD-002~004 零回归 |
| D-2 | insets 落位从 XML `fitsSystemWindows` 改为 `SystemBarController` 代码监听 | A 形态需**消费** insets（WebView env()=0 与桥回 0 一致）；B 形态需**透传**（env()=真实值）；XML 无法运行时切换 |
| D-3 | `getSystemBarHeight` 直接读最近一次派发的 insets（px→dp，两位小数） | 契约「建议同步返回」；每次调用重读满足「横竖屏 / 分屏切换后可重新获取」 |
| D-4 | 状态栏样式经 `WindowCompat.getInsetsController(...).isAppearanceLightStatusBars` | androidx core 兼容 minSdk 24~API 37；主题 `windowLightStatusBar` 作为初始值，运行时覆盖（§4.6 以最后一次为准） |
| D-5 | `setSystemBarStyle` 入参校验：缺 / 非 boolean 回 -3 | 与 demo 既有参数纪律一致（pushWindow / openMapNavigation 同口径） |
| D-6 | 自测页自绘导航进入即按顶部背景调 `setSystemBarStyle`（仅 statusBarHeight>0 时） | §4.6 调用时机 + §4.5/§4.6 协同的正确 H5 接入示范；A 形态（高度 0）无需调用 |
| D-7 | 修复 `tools/cdp-eval.ps1` 编码（补 UTF-8 BOM，零逻辑改动） | 本机 Windows PowerShell 5.1 对无 BOM UTF-8 按 GBK 解析致 param 块解析失败；JSD-005 冒烟依赖该工具 |

## 风险与对策

| 风险 | 对策 |
| --- | --- |
| WebView 版本差异导致 env() 不回报系统栏 | 冒烟实测（API 37 模拟器 Chromium WebView：env()=24 与桥一致）；若不一致按 §4.5 一致性裁决记录 |
| A→B→A 切换后布局残留 | 切换后 `requestApplyInsets` 重派发；冒烟做循环回归（AC-9） |
| B 形态下外部页面（C 端联调）顶到状态栏下 | 默认 A；B 仅验证期手动开启（hint 文案说明）；联调入口回归不受影响 |
| JBR 25 无法运行 Gradle 8.13 | 本机备 Temurin 21（DevCache，不入库）仅作构建 JDK；工程配置零改动 |
