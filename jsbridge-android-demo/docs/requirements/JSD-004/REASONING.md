# JSD-004 REASONING：设计决策记录

> 需求号：JSD-004 ｜ updated: 2026-12-19 ｜ owner: JohnieXu
> 输入：`PRD.md` v1、`JSD-004-需求分析.md`、仓库事实（Phase2 已读：`HomeActivity.kt` / `MainActivity.kt` / `activity_home.xml` / `activity_main.xml` / `dialog_debug_panel.xml` / `strings.xml` / `themes.xml` / `bg_badge.xml` / `ic_tune_24.xml` / `build.gradle.kts` / `AndroidManifest.xml`）、Material 1.14.0 AAR `values.xml` 实测、会话内设计稿（选定「主次卡片」+「分区卡片」）
> 关联：`开发方案.md` §3 / §4 / §5 / §9

## 1. 设计推演六项

| 项 | 结论 |
| --- | --- |
| 新建与复用 | 复用：`MaterialCardView` / `Chip` / `MaterialButton`（filled / tonal / text / icon）/ `TextInputLayout` / `MaterialSwitch` / `BottomSheetDialog` / `NestedScrollView`（均来自已在依赖的 Material 1.14.0）；`setupFab` 手势、`loadUrl` / `setupLocationTier` / `requestLocationPermission` / `copyLog` 逻辑原样；`StatusLog` / `WindowStack` / `BridgeWindow` / `AmapJsBridge` 零改动。新建：10 个 24dp 矢量图标、`bg_badge_count` / `bg_spinner_field` / `bg_log` 三个 shape、`item_tier*` 两个 item 布局、`ui/UrlDisplay.kt`（纯函数）。详见开发方案 §7 |
| 架构 | 入口页 = `HomeActivity` + 五个视图绑定（两卡 / 说明头 / 说明体 / 箭头），无新状态；容器页 = `fabWrap`（拖动容器）+ `MaterialButton` 胶囊 + `TextView` 徽标；面板 = `BottomSheetDialog` + `NestedScrollView` + 头部 + 四张 `MaterialCardView`；副标题走 `UrlDisplay.short` 纯函数；窗口栈 / 日志 / 桥层次不变 |
| 模块拆分 | `ui/UrlDisplay.kt` 只管展示用字符串（无 Android 依赖，JVM 可测）；`MainActivity` 只管面板 / FAB / 副标题编排，不改任何业务逻辑；`HomeActivity` 只管入口跳转与说明折叠；`bridge/*` `window/*` `location/*` `log/*` 不动 |
| 关键链路 | 入口：卡点击 → `open(EXTRA_ENTRY)` → 容器；面板：FAB → `show()` + 同步（URL / 档位 / 总闸 / 日志 / 副标题）→ `markRead` 隐藏徽标；地址：`isAllowed` 不通过 → 日志 + 面板保留，通过 → `dismiss` + `reset` + 副标题刷新；异常：面板打开时 Activity 销毁 → `onDestroy` dismiss；剪贴板失败 → Toast；真机按钮行 `maxLines=1` 防换行 |
| 风险 | 开发方案 §10（R-01~R-08、T-01~T-03） |
| 验证策略 | JVM 单测（新增 `UrlDisplayTest`；既有 5 个测试类回归）+ 自测页自动 12/12 + 手动 13~22 + 导航栏四档 CDP + 本期 AC-1~19 走查（含窄屏 `Small_Phone`）+ JSD-003 AC-1~26 全量回归；四类等价证据见开发方案 §11 |

## 2. 关键决策（候选 / 证据 / 取舍）

### D-01 档位选择控件（TBD-1）→ 沿用 `Spinner` + M3 item 样式（用户按推荐确认）

- 证据：`MainActivity.setupLocationTier` 用 `ArrayAdapter(this, android.R.layout.simple_spinner_dropdown_item, …)`，并以 `tier == locationProvider.tier` 守卫拦截 `AdapterView.onItemSelected` 的异步重复派发（JSD-003 D-15 / AC-8）。
- A `Spinner` + 自定义 `item_tier` / `item_tier_dropdown` + `bg_spinner_field`（选用）：视觉仍是下拉（与稿一致），事件模型不变，守卫有效，R-06 归零。
- B `MaterialAutoCompleteTextView`：M3 exposed dropdown，`onItemClick` 同步派发，但需 `TextInputLayout` 包裹、`inputType=none`、处理焦点 / 软键盘 / 弹窗层级，新变量多于收益。
- C `MaterialButtonToggleGroup`：偏离设计稿下拉形态；三档文案在 393dp 下需缩写。

### D-02 图标资源（TBD-2）→ 手写 Material Symbols 24dp `vector`（用户按推荐确认）

- 证据：本仓 `ic_tune_24.xml` / `ic_arrow_back_24.xml` 即 Material 路径数据手写 `vector`；依赖仅 `material:1.14.0`（Views 体系无官方 Material Icons artifact，Compose 的 `material-icons-core` 不适用）。
- A 手写 `vector`（选用）：零新增依赖、与先例一致、着色由 `iconTint` / `tint` 控制。
- B 引入图标库：违反 PRD「零新增依赖」，否决。
- C 文字符号：偏离设计稿，否决。

### D-03 FAB 实现 → `MaterialButton` 胶囊 + 现有拖动容器

- A `MaterialButton`（`TonalButton.Icon`，`cornerRadius=20dp`，`minHeight=40dp`，`elevation=3dp`）（选用）：高度 / 内边距 / 图标 / 文字全部可控，`performClick()` 兼容现有 `touchSlop` 判定。
- B `ExtendedFloatingActionButton`：高度由组件约束（56dp 级），与稿 40dp 不符，改高需覆盖样式。
- C `Chip`：32dp、语义为标签，否决。
- 拖动监听仍挂在 `fabDebug`，`fabWrap` 宽度变宽后 `coerceIn` 守卫（JSD-003 CodeReview F-2）仍成立。

### D-04 入口卡实现 → `MaterialCardView` + 行布局 + ripple；标签用非点击 `Chip`

- 容器色（`colorPrimaryContainer` / `colorSurface` + 描边）由 M3 `CardView` 属性直接表达；行内图标容器 + 文本列 + 箭头用 `LinearLayout` 即可，无需 `ConstraintLayout`。
- 标签用 `Widget.Material3.Chip.Suggestion`，`clickable=false` `focusable=false`（T-02），自动获得胶囊着色；不自绘 chip 背景（主题属性 + 透明度在 shape 中难以表达）。

### D-05 说明卡折叠 → 可见性切换 + 箭头旋转

- `guideBody` `GONE`/`VISIBLE` + `ic_expand_more_24` `rotation` 0/180（`animate()`），无过渡库、无状态持久化；`TransitionManager` 收益小，`ExpandableLayout` 违反零新增依赖。

### D-06 面板滚动 → 根 `NestedScrollView`，日志区内部滚动

- 头部 + 四卡在真机（≈393dp 宽、≈780dp 可用高）内不超屏；超屏时整体可滚（PRD REQ-008）。日志区 170dp 固定并保留内部 `ScrollView`（JSD-003 行为不变）；嵌套滚动手感由 T-03 真机验证。

### D-07 状态栏 → `themes.xml` 两属性

- 证据：Material 1.14.0 AAR `values.xml` 实测 `Base.V14.Theme.Material3.Light` 未设 `statusBarColor`，且 `colorPrimaryDark = ?attr/colorPrimary`；父主题 `Theme.MaterialComponents.Light` 把状态栏映射到 `colorPrimaryDark` → 现状紫色。
- A `AppTheme` 加 `android:statusBarColor="?attr/colorSurface"` + `android:windowLightStatusBar="true"`（选用）：与主题同源、两页一致、不改 insets。
- B 代码设置 `window.statusBarColor`：两 Activity 重复，且与 XML 主题分裂。
- C `EdgeToEdge.enable()`：改变 insets 处理方式，JSD-003 已用 `fitsSystemWindows` 解决，不重开。

### D-08 副标题前缀 → 按栈深「根窗口 / 窗口 N」

- PRD REQ-004 写「根窗口 · 当前 URL 简写」，但面板预填的是**顶层**窗口 URL；`pushWindow` 子窗口在栈时称其「根窗口」会误导。细化：`stack.size == 1` → 「根窗口」；否则「窗口 N」。AC-7 在根窗口场景下与 PRD 文案一致，不改 AC。

### D-09 日志区高度 → 170dp 固定

- PRD / 设计稿规格；不做可拖拽（设计稿的滑块仅用于对齐预览）。

### D-10 strings 重构 → 按 TASK 分批改键

- V02 改入口页键、V03 改面板键，每个 TASK 结束工程可编译；一次性全量改名会产生中间编译失败态。

### D-11 回归策略 → JSD-003 AC 26 + 本期 AC 19 全量

- 本需求前提是「核心验证项不受影响」，等价基线 14 行需四类证据回填；导航栏四档（AC-20~26）用 `cdp-eval.ps1` 批量驱动降低成本。

## 3. 复用资产与新建理由（摘要，详见开发方案 §7）

- 直接复用：`MaterialCardView` / `Chip` / `MaterialButton` / `TextInputLayout` / `MaterialSwitch` / `BottomSheetDialog` / `NestedScrollView`；`setupFab` 手势、`loadUrl` / `setupLocationTier` / `requestLocationPermission` / `copyLog`；`StatusLog` / `WindowStack` / `BridgeWindow` / `AmapJsBridge` 零改动；`ic_tune_24` / `ic_arrow_back_24`。
- 新建：10 个矢量图标（现无烧瓶 / 地球 / 信息 / 钥匙 / 卡 / 登出 / 删除 / 复制 / 右箭头 / 展开箭头）；`bg_badge_count`（现 `bg_badge` 为圆点，无法承载计数）；`bg_spinner_field` / `bg_log`（现无对应 shape）；`item_tier*`（现为 `android.R.layout` 系统布局，样式与 M3 不一致）；`ui/UrlDisplay.kt`（现无 URL 展示工具，副标题为新需求）。

## 4. 被否决 / 保留观察

- 否决：`MaterialAutoCompleteTextView` 档位控件（新焦点 / 键盘变量）；`MaterialButtonToggleGroup`（偏离稿）；图标库依赖（违反零新增依赖）；`ExtendedFloatingActionButton`（高度不符）；`Chip` 作 FAB（语义 / 高度不符）；`TransitionManager` / `ExpandableLayout`（收益小 / 新依赖）；代码设置状态栏色（与主题分裂）；`EdgeToEdge.enable()`（重开 insets 问题）；一次性全量改 strings（中间态不可编译）；抽查式回归（违背「核心验证项不受影响」前提）。
- 保留观察：胶囊 FAB 遮挡范围（R-02，联调核实）；`NestedScrollView` 与日志 `ScrollView` 嵌套滚动手感（T-03，真机验证）；设计稿与真机字体差异（R-05，AC-19 记录）。