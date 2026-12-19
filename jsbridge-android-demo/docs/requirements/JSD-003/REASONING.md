# JSD-003 REASONING：设计决策记录

> 需求号：JSD-003 ｜ updated: 2026-12-19 ｜ owner: JohnieXu
> 输入：`PRD.md` v2、`JSD-003-需求分析.md`、仓库事实（Phase2 已读代码：`MainActivity.kt` / `window/*` / `bridge/AmapJsBridge.kt` / `activity_main.xml` / `build.gradle.kts`）、Material 版本实测（Google Maven + AAR 元数据）
> 关联：`开发方案.md` §3 / §4 / §9

## 1. 设计推演六项

| 项 | 结论 |
| --- | --- |
| 新建与复用 | 复用：`windowContainer` + `BridgeWindow` / `WindowStack`、`loadUrl` + 白名单、定位档位与授权逻辑、`tools/cdp-eval.ps1`、`test.html` 结构。新建：`log/StatusLog`、`window/NavBarPolicy`、调试面板（`BottomSheetDialog` + 布局）、FAB、窗口 `MaterialToolbar`。详见开发方案 §6 |
| 架构 | 容器页（WebView 全屏 + FAB + 面板）→ `WindowStack`（栈 + 总闸）→ `BridgeWindow`（根布局 = Toolbar(可选) + WebView + 专属桥实例）→ `AmapJsBridge`；日志走 `StatusLog`（Activity 内持有，面板与 FAB 徽标消费）；导航栏规则走 `NavBarPolicy` 纯函数 |
| 模块拆分 | `log/` 只管日志缓冲与未读；`window/` 管 WebView 生命周期、导航与导航栏视图；`bridge/` 只管契约（`setTitle` 改调窗口 API，不含视图逻辑）；`MainActivity` 只管面板 / FAB / 返回键编排 |
| 关键链路 | 面板日志：`onStatus` → `StatusLog.append` → 面板打开则刷新、关闭则徽标；导航栏：`pushWindow` → `NavBarPolicy.resolve` → 建栏 / 不建栏 → `onReceivedTitle` 跟随（仅 h5Title 模式）→ 返回键走 `stack.onBackPressed`；异常：面板打开时 Activity 销毁、网页标题为空、剪贴板不可用 |
| 风险 | 开发方案 §9（R-01~R-08、T-01~T-03） |
| 验证策略 | JVM 单测（`NavBarPolicyTest` 四档 + 组合冲突 + 总闸；`StatusLogTest` 环形 / 时间戳 / 未读）+ 自测页自动 12/12 + 手动 13~22 + 模拟器 / 真机走查 + CDP 驱动四档 |

## 2. 关键决策（候选 / 证据 / 取舍）

### D-01 Material 版本 → 1.14.0（TBD-1 核定，用户按推荐确认）

- 证据（2026-12-19 Google Maven + AAR 元数据实测）：`material:1.14.0` minSdk 23 / minCompileSdk 1 / minAGP 1.0.0；传递依赖 `core:1.16.0`（minCompileSdk 35 / minAGP 8.6.0）、`appcompat:1.7.0`（minCompileSdk 34）。本工程 minSdk 24 / compileSdk 36 / AGP 8.13.1 全部满足。
- A 1.14.0（选用）：最新稳定版，Material3 组件最新；1.13.0 minSdk 21 但 core 1.6.0 更老，无额外收益。
- 备选：构建门禁（AC-17）不通过则降 1.13.0，规则不变。

### D-02 调试面板承载 → `BottomSheetDialog` + XML 布局

- A `BottomSheetDialog` + 自定义布局（选用，PRD D2）：Material 标准底部弹层，WebView 上半部分可见，便于日志与页面对照；XML 直接复用现有控件（`EditText` / `Spinner` / `Button`）。
- B `BottomSheetDialogFragment`：生命周期更规范，但 demo 无需跨配置变更保留，增加样板。
- C 独立 Activity：WebView 不可见，无法对照；与「弹层」诉求不符。

### D-03 日志列表控件 → `TextView` + `ScrollView`

- 200 行 × 约 80 字符 ≈ 16KB，`TextView` 追加文本足够；自动滚底用 `scrollTo` 简单可靠。
- `RecyclerView` 需 Adapter 与差异更新，demo 收益低。

### D-04 日志归属 → Activity 内 `StatusLog`（非全局单例）

- 日志只在容器会话内有意义；Activity 销毁即释放。单例会跨入口残留且需手动清理。

### D-05 返回键 → `OnBackPressedDispatcher`（AppCompat 标准方式）

- `AppCompatActivity` 下覆写 `onBackPressed()` 在 API 33+ 已 deprecated（仍可用）；`OnBackPressedDispatcher.addCallback` 为推荐方式，且便于「面板开 → 关面板」优先。
- 导航栏返回键**复用同一逻辑**（`stack.onBackPressed()`），保证与系统返回键一致（PRD D11）。

### D-06 窗口视图结构 → `BridgeWindow.rootView`（Toolbar(可选) + WebView）

- A 每窗口自带根布局（选用）：导航栏按窗口独立配置（`hideBar` / `title` / `h5Title` 是每窗口入参），`pop` 整体移除，与「一窗口 = WebView + 桥 + 策略」模型一致。
- B 容器层单 Toolbar 按顶层窗口切换：需同步顶层窗口的标题 / 显隐状态，`popWindow` / 自动关窗后要回填上层状态，易错。

### D-07 导航栏规则 → 独立纯函数 `NavBarPolicy`

- 五级优先级 + 组合冲突（PRD 流程 7 / 需求分析 §7.1）是契约级规则，独立纯 Kotlin（`resolve(masterOn, title, url): NavBarSpec`）可 JVM 单测逐条锚定，避免散落在 `BridgeWindow` 里难测。
- query 解析只认 `hideBar=1` / `h5Title=1`（与中旅口径一致），不做别名。

### D-08 `h5Title=1` 标题持续跟随网页标题（用户按推荐确认）

- `WebChromeClient.onReceivedTitle` 每次更新导航栏（SPA 路由切换改 `document.title` 也要跟）；`title` 入参模式固定，仅 `setTitle` 显式调用才改。
- 备选「只取首次」被否：与「标题取网页标题」语义不符。

### D-09 自测页补手动用例 19~22（用户按推荐确认）

- 19 带 `title` 有栏 / 20 `hideBar=1` 无栏 / 21 `h5Title=1` 有栏取网页标题 / 22 无参无栏；手动项不进「一键自动用例」，AC-16 的 12/12 不变。
- 价值：真机不连 adb 也能手动回归四档；与 CDP 驱动双保险。

### D-10 导航栏总闸归属 → `WindowStack.masterNavBarEnabled`（仅影响之后新开窗口）

- 开关由面板写入 `WindowStack`，`push()` 时读取；已开窗口不变（PRD 流程 8）。会话内有效，不持久化。

### D-11 FAB 拖动 → `FloatingActionButton` + `OnTouchListener` 手势 + `animate()` 贴边

- framework 手势即可实现拖动 / 区分点击 / 松手吸附左右边；不引入拖动库。半透明（alpha 0.6）降低遮挡；未读徽标用 FAB 内叠加小圆点 `View`（Material `BadgeDrawable` 需 `NavigationBarView`/`BottomNavigationView` 等宿主或 `BadgeDrawable` 直接 attach 到 FAB 亦可——选叠加 `View` 最简且可控）。

### D-12 面板模态 → `BottomSheetDialog` 默认 modal

- 遮罩拦截页面点击，返回键 / 遮罩关闭；不做非模态（demo 无「边看边点页面」诉求，非模态需额外处理焦点与返回键）。

## 3. 复用资产与新建理由（摘要，详见开发方案 §6）

- 直接复用：`windowContainer` / `BridgeWindow` / `WindowStack`（扩展 rootView、总闸、标题）、`loadUrl` + `BridgeConfig.isAllowed`、`setupLocationTier` / `requestLocationPermission`、`tools/cdp-eval.ps1`、`test.html` 用例结构。
- 新建：`StatusLog`（现 `appendStatus` 6 行、无时间戳、不同步 logcat，不满足 REQ-006/007）、`NavBarPolicy`（现无导航栏概念）、面板 / FAB / `MaterialToolbar`（现无此 UI）。

## 4. 被否决 / 保留观察

- 否决：独立 Activity 面板（无法对照页面）、容器层单 Toolbar（状态同步易错）、`RecyclerView` 日志（过度设计）、`BottomSheetDialogFragment`（样板多无收益）。
- 保留观察：`pay-transit.html` `<h1>` 与原生栏视觉重复（R-08，不改页面）；电信侧 `hideBar` / `h5Title` 支持口径（TBD-2）。
## 5. Phase3 实现补充决策（模块内最小决策，已同步方案 / 进度）

### D-13 返回键「可后退」判定与执行 → 后退列表 + `history.back()`

- 真机实测：JS 触发的跨文档导航后 `WebView.canGoBack()=false`、`goBack()` no-op，但 `copyBackForwardList()` 有条目（`index=1/2`）；页面侧 `history.back()` 可靠。
- 取舍：与 v2 §5.3-3「H5 页面内部返回由 history.back() 处理」一致；导航栏返回键与系统返回键共用 `WindowStack.onBackPressed()`。沉淀：`docs/retro/2026-12-19-webview-返回键canGoBack不可靠改用history.back.md`。

### D-14 Android 15+ edge-to-edge → 根布局 `fitsSystemWindows`

- 模拟器 API 36 实测：targetSdk 36 被强制 edge-to-edge，WebView 2399px 延伸到状态栏下，违反 PRD 非目标「不做沉浸式」。
- 取舍：两页根布局 `android:fitsSystemWindows="true"`（旧系统无副作用）；复测容器 `[0,63][1080,2337]`。沉淀：`docs/retro/2026-12-19-api35-edge-to-edge强制需fitsSystemWindows.md`。

### D-15（小项）面板同步控件不重建 provider；徽标 elevation

- `AdapterView.onItemSelected` 异步派发 → 同档位不重建；`Switch` 用 `syncingPanel` 拦截同步回调（`SwitchCompat` 无公开 listener getter）。徽标 `elevation=8dp` 高于 FAB 的 Z 序。