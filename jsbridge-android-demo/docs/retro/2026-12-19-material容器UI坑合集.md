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

## 坑 6（JSD-004）：`TextView.textIsSelectable=true` 会吞掉拖动手势——滚动容器内「可选中文本」无法拖动滚动

- **现象**：日志区改为 `NestedScrollView` 后，在日志文本上拖动仍不滚动（触摸被 `TextView` 自己消费）。
- **根因**：`setTextIsSelectable(true)` 会把 `TextView` 设为 `clickable / focusableInTouchMode`，`onTouchEvent` 消费全部移动事件，父容器拿不到拖动。
- **规则**：滚动容器内的日志类文本**不要用 `textIsSelectable`**（复制走复制按钮）；另：开面板不自动弹软键盘 = 对话框窗口设 `SOFT_INPUT_STATE_HIDDEN`（仅首次获焦隐藏）+ 根容器 `descendantFocusability="beforeDescendants"` + `focusableInTouchMode="true"`（首焦点给根容器，用户点输入框才弹键盘）。**勿用 `ALWAYS_HIDDEN`**——会永久压制键盘，点输入框也弹不出（真机实测）。

## 坑 7（JSD-004）：面板根 `NestedScrollView` 会「截断」内层 `NestedScrollView` 的嵌套滚动链——BottomSheet 面板里日志区被整体拖走

- **现象**：BottomSheetDialog 内日志区已是 `NestedScrollView`（嵌套滚动启用），在日志区下滑仍把整个面板拖走（`dispatchNestedPreScroll` 的 `consumed == dy` 全量消费，日志区零滚动回调）。
- **根因**：`NestedScrollView` 同时实现 NestedScrollingParent + Child。日志区 `startNestedScroll` 后被**最近父级（面板根 NestedScrollView）接受**，根再以**自己名义**向上转发（Behavior 看到的嵌套 target=根，不是日志区）；面板不超高时根 `canScrollVertically(-1)==false`，`BottomSheetBehavior.onNestedPreScroll` 判定「内容已到边界」→ 拖拽 sheet。material 1.14 的 `populateScrollingChildren` 从 sheet 递归收集滚动容器时「命中即 return」（根先命中，内层日志区永远进不了登记列表）。
- **规则**：BottomSheet 面板内「内层独立滚动区 + 外层整体滚动」共存时，**内层滚动区用代码设置 `isNestedScrollingEnabled = false`**（构造后设置；勿写 XML 属性——androidx.core 1.16+ NestedScrollView 构造器有 NPE 风险），阻断其被根中转的嵌套协商；外层拖拽手势仍由根容器 / Behavior 正常处理。代价：内层滚到边界后不再自动交接拖拽面板（面板整体滚场景在真机不超高时不受影响）。
- **实证方法**：给内层滚动区加 `dispatchNestedPreScroll` 日志看 `consumed` 值 + `onScrollChanged` 是否触发，一次定位「谁消费了手势」；不要凭 NestedScrollingParent 契约推测。