# Material 容器 UI 坑合集（JSD-003）

> 需求：JSD-003 ｜ 日期：2026-12-19 ｜ 阶段：Phase3 U04 / U05 自测 ｜ 严重度：功能缺陷 ×2、视觉缺陷 ×1、实现陷阱 ×1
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