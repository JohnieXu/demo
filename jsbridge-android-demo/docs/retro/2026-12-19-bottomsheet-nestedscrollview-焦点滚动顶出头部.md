# BottomSheet 内 NestedScrollView：内层 ScrollView.fullScroll 取焦点把面板顶部顶出窗口

> 需求：JSD-004 ｜ 日期：2026-12-19 ｜ 阶段：Phase3 V05 `Small_Phone` 自测 ｜ 严重度：UI 缺陷（小屏开面板看不到头部「返回入口」）
> 关联：`docs/ARCHITECTURE.md`「目录职责」、`docs/requirements/JSD-004/开发方案.md` R-01 / AC-15、`2026-12-19-material容器UI坑合集.md`

## 现象

`Small_Phone`（720×1280 @320dpi，≈360dp 宽 / 640dp 高）打开调试面板：BottomSheet 已展开到窗口高度，但把手、标题「调试面板」、副标题与「返回入口」全部不可见，首屏直接从「地址」卡开始；手指下拉后头部才出现。真机 Redmi K30（可用高 ≈ 780dp）不复现。

## 根因

面板根为 `NestedScrollView`，内容高于窗口时可内部滚动；日志卡内还有一个 `ScrollView`（170dp）。`renderLog()` 用 `logScroll.post { logScroll.fullScroll(View.FOCUS_DOWN) }` 滚到底——`ScrollView.fullScroll` 会 `scrollAndFocus`，把焦点交给可选中（`textIsSelectable`）的日志文本；焦点请求冒泡到外层 `NestedScrollView.requestChildFocus → scrollToChild`。此时 sheet 尚在展开动画中、外层高度还是半屏的测量值，于是被滚到该高度下的最大偏移；展开到全高后偏移保留在 ≈150px，顶部被顶出窗口。真机内容不超屏，外层无可滚动范围，故不复现。

## 排错过程中被否决的两次尝试（实测无效）

1. `dialog.behavior.maxHeight = 窗口高度`（Material 1.14 有 `BottomSheetBehavior.setMaxHeight`）——CoordinatorLayout 测量时已把 sheet 钳到父高度，`maxHeight` 不改变内层滚动偏移。
2. `OnGlobalLayoutListener` 里把 `NestedScrollView` 高度钉到父高度——内层高度本就等于父高度，条件不成立。

## 修正

`renderLog()` 改为不取焦点的滚动：

```kotlin
// 用 scrollTo 而非 fullScroll：fullScroll 会把焦点交给可选中的日志文本，触发外层 NestedScrollView.scrollToChild
logScroll.post { logScroll.scrollTo(0, logScroll.getChildAt(0)?.bottom ?: 0) }
```

`Small_Phone` 复测：面板首屏头部可见，内容可内部滚动；真机形态与自动滚底不变。

## 规则沉淀

- BottomSheet 内套 `NestedScrollView` + 内层 `ScrollView` 时，**不要用 `fullScroll()` / `requestFocus()` 类会转移焦点的滚动**；用 `scrollTo()` / `smoothScrollTo()`。
- 面板类 UI 必须在**可用高度小于内容**的设备（`Small_Phone`）上走查一次，真机（高屏）无法暴露该类问题。