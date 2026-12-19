# Material 容器 UI 坑合集（JSD-003 / JSD-004）

> 需求：JSD-003 / JSD-004 ｜ 日期：2026-12-19 ｜ 阶段：Phase3 自测（JSD-003 U04 / U05；JSD-004 发布后体验修复）｜ 严重度：功能缺陷 ×2、视觉缺陷 ×1、实现陷阱 ×1、UX 缺陷 ×2
> 关联：`docs/ARCHITECTURE.md`「窗口栈与导航拦截」、`requirements/JSD-003/JSD-003-冒烟执行报告.md` §4

> 一坑一档原则下本可拆 4 篇；因均为「AndroidX Material 容器 UI」同类实现陷阱且已在代码注释就地标注，合档沉淀（K-6，用户 2026-12-19 裁决沉淀）。

## 坑 1：`LinearLayout.addView` 默认 `WRAP_CONTENT`——Toolbar 只包住内容、透出下层窗口

- **现象**：`pushWindow` 新窗口的 `MaterialToolbar` 只显示「← 收银台」一小块，右侧透出下层旧页面的 `<h1>`。
- **根因**：`addView` 未带 `LayoutParams` 时 `LinearLayout.generateDefaultLayoutParams()` 返回 `WRAP_CONTENT × WRAP_CONTENT`；Toolbar 背景未显式设色时还会透出下层。
- **规则**：代码构建 `MaterialToolbar` 必须显式 `LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT)` + 不透明主题背景（`MaterialColors.getColor(context, com.google.android.material.R.attr.colorSurface, …)`）。

## 坑 2：`AdapterView.onItemSelected` 异步派发——挂回 listener 后才触发，导致无谓重建资源

- **现象**：打开调试面板时同步 Spinner 选中项（先摘 listener → `setSelection` → 挂回），仍触发 `onItemSelected` → 释放并重建定位 provider（系统档位会注销进行中的定位监听）。
- **根因**：`AdapterView.setSelection` → `selectionChanged()` 通过 `post(mSelectionNotifier)` **异步**派发，执行时 listener 已挂回；同步标志位对 Spinner 无效。
- **规则**：`onItemSelected` 内先比较「目标项 == 当前项」，相同直接返回（语义级修复：重复选择不应重建资源）；`Switch` 的 `setChecked` 回调为**同步**触发，可用标志位拦截；`SwitchCompat` 没有公开的 `onCheckedChangeListener` getter，无法摘挂。

## 坑 3：FAB 的 `elevation` 按 Z 序盖住同级徽标

- **现象**：未读徽标逻辑正确（`VISIBLE`）但屏幕上看不到。
- **根因**：同一父布局内 Android 按 Z（`elevation + translationZ`）决定绘制顺序，FAB 默认 `elevation` 6dp，徽标 0dp 被完全盖住；像素扫描找不到徽标红色即证据。
- **规则**：叠在 FAB 上的角标 / 徽标须 `elevation` 高于 FAB（本例 8dp）。

## 坑 4：`BottomSheetDialog` 响应 `KEYCODE_ESCAPE`

- **现象**：adb `input keyevent 111`（想收软键盘）直接关闭了调试面板。
- **规则**：收键盘只用 `KEYCODE_BACK`（IME 显示时由 IME 消费，不触发容器返回）；ESC 会 `cancel` 对话框。

## 验证

`assets/device/phase3-u04-01-title-bar.png`（坑 1 修复后）、`phase3-u05-13-tier-permission.png`（坑 2 修复后无多余「切换档位」日志）、`phase3-u05-10-badge-unread.png`（坑 3 修复后徽标可见）；`BUILD.md`「调试面板驱动」记录坑 4。
## 坑 5（JSD-004）：面板根换 `NestedScrollView` 后，内层日志 `ScrollView` 被外层抢滚动

- **现象**：调试面板根改为 `NestedScrollView` 后，日志区（普通 `ScrollView`）无法独立滚动——在日志区内拖动，滚的是整个面板，日志看不全。
- **根因**：普通 `ScrollView` 不实现 `NestedScrollingChild` 嵌套滚动协议，手势被支持该协议的外层 `NestedScrollView` 抢走。
- **规则**：滚动容器嵌套时**内外都用 `NestedScrollView`**（支持嵌套滚动协议，到边后平滑交接给外层）。

## 坑 6（JSD-004）：`TextView.textIsSelectable=true` 在自定义 `dispatchTouchEvent` 拦截锁下可与独立滚动共存

- **现象**：早期修复滚动时误删了 `android:textIsSelectable="true"`，导致日志失去长按自由选中能力；同时若仅在滚动容器的 `setOnTouchListener` 中调用 `requestDisallowInterceptTouchEvent(true)`，一旦恢复 `textIsSelectable="true"`，`TextView` 会消费 `ACTION_DOWN`，父容器的 `onTouchListener` 根本不会触发，拖动日志又会被外层 `NestedScrollView` 抢走。
- **根因**：`textIsSelectable="true"` 会使 `TextView` 消费 `ACTION_DOWN`，普通拖动本身仍会被 `NestedScrollView.onInterceptTouchEvent` 在 `ACTION_MOVE` 接管（并不吞普通拖动）；真正失效的原因是 `onTouchListener` 拿不到被子视图消费的 `ACTION_DOWN`。
- **规则**：把 `requestDisallowInterceptTouchEvent(true/false)` 放在子滚动容器的 **`dispatchTouchEvent`** 入口（见 `ui/IndependentScrollView.kt`），即可同时保留 `textIsSelectable="true"` 的长按自由选中/拖拽手柄与独立滚动；另：开面板不自动弹软键盘 = 对话框窗口设 `SOFT_INPUT_STATE_HIDDEN`（仅首次获焦隐藏）+ 根容器 `descendantFocusability="beforeDescendants"` + `focusableInTouchMode="true"`（首焦点给根容器，用户点输入框才弹键盘）。**勿用 `ALWAYS_HIDDEN`**——会永久压制键盘，点输入框也弹不出（真机实测）。

## 坑 7（JSD-004）：面板根 `NestedScrollView` 会「截断」内层 `NestedScrollView` 链且在禁用嵌套滚动后抢手势——BottomSheet 面板里日志区被整体拖走

- **现象**：BottomSheetDialog 内日志区已是 `NestedScrollView`：
  1. 开启嵌套滚动时，在日志区下滑把整个面板拖走（`dispatchNestedPreScroll` 的 `consumed == dy` 全量消费，日志区零滚动回调）；
  2. 仅设 `logScroll.isNestedScrollingEnabled = false` 后，在 Redmi K30 真机（1080×2400，面板不超高）上**仍**把整个面板拖走、日志区零滚动。
- **根因（双层机制，已反编译 `material 1.14.0` 与 `androidx.core 1.16.0` 字节码 + 真机复现证实）**：
  1. **开启嵌套滚动时**：`NestedScrollView` 同时实现 NestedScrollingParent + Child。日志区 `startNestedScroll` 被最近父级（面板根 `NestedScrollView`）接受，根再以自己名义转发给 `BottomSheetBehavior`（`target=根`，而非日志区）；面板不超高时根 `canScrollVertically(-1)==false`，`BottomSheetBehavior.onNestedPreScroll` 判定「内容已到边界」→ 拖拽 sheet。material 1.14 的 `populateScrollingChildren` 递归收集滚动容器时「命中即 return」（根先命中，内层日志区进不了登记列表）。
  2. **仅禁用嵌套滚动时**：日志区不再调用 `startNestedScroll`，导致外层 `NestedScrollView.getNestedScrollAxes()` 为 `0`。在 `ACTION_MOVE` 自上而下分发时，外层 `NestedScrollView.onInterceptTouchEvent` 先于日志区 `onTouchEvent` 执行，命中 `yDiff > mTouchSlop && (getNestedScrollAxes() & SCROLL_AXIS_VERTICAL) == 0` → 直接抢走触摸（`mIsBeingDragged = true`），再以自己的名义转发到 `BottomSheetBehavior` 拖走面板。
- **规则**：BottomSheet 面板内「内层独立滚动区 + 外层整体滚动」共存时，统一使用 `ui/IndependentScrollView`，**两步缺一不可**：
  1. 构造完成后代码设置 `isNestedScrollingEnabled = false`（勿写 XML 属性——androidx.core 1.16+ `NestedScrollView` 构造器有 NPE 风险），阻断嵌套滚动被根中转；
  2. 在 `dispatchTouchEvent`（而非 `onTouchListener`，以兼容 `textIsSelectable` 等会消费 `ACTION_DOWN` 的子视图）里：`ACTION_DOWN` 且 `canScrollVertically(-1) || canScrollVertically(1)` 时调用 `parent?.requestDisallowInterceptTouchEvent(true)`，`ACTION_UP` / `ACTION_CANCEL` 在 `finally` 中置回 `false`。
  日志区外及内容未溢出时仍由外层容器 / Behavior 正常滚动与拖拽面板。代价：内层可滚动时滑到边界不再自动交接拖拽面板。
- **实证方法**：除了看 `dispatchNestedPreScroll`，还要区分「嵌套协商消费」与「外层 `onInterceptTouchEvent` 抢手势」；修复后必须在**真机**上用面板不超高的场景实测「日志区内上下滑 + 长按选中 + 拖拽选区手柄 + 点文本不弹键盘 + 头部下滑 + 输入框弹键盘」。