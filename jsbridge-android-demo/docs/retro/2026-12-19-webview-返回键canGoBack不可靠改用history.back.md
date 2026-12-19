# WebView 返回键：`canGoBack()` / `goBack()` 对 JS 触发的导航不可靠

> 需求：JSD-003 ｜ 日期：2026-12-19 ｜ 阶段：Phase3 U04 自测 ｜ 严重度：功能缺陷（「可后退则后退」失效，直接关窗）
> 关联：`docs/ARCHITECTURE.md`「窗口栈与导航拦截」、`AGENTS.md`「契约关键约定」6 / 8

## 现象

有栏窗口内经 `location.href` 跳到另一页面后，点导航栏返回箭头或按系统返回键，窗口被**直接关闭**而非页内后退。决策日志：`返回键：栈=2｜canGoBack=false｜历史=1/2`——后退列表明确有 2 条、当前在第 1 条，`canGoBack()` 却返回 false；改用 `goBack()` 仍 no-op（无「加载中」）。`history.pushState` 同样不使 `canGoBack()` 为 true。

环境：Redmi K30 / Android 12（MIUI WebView）；虚拟主机资源与真实网络 URL（`ts-h5.ourtour.com`）均复现。

## 根因

该 WebView 的导航控制器对 JS 发起的导航，「可后退」判定状态与后退列表不同步；`goBack()` 内部按同一判定短路。JSD-002 只验证过关窗层级（栈 >1 → pop），未验证页内后退，故未暴露。

## 正确规则

- 「可后退」判断：`webView.copyBackForwardList().currentIndex > 0`，不用 `canGoBack()`。
- 后退执行：`webView.evaluateJavascript("history.back();", null)`，不用 `webView.goBack()`；这也与 v2 §5.3-3「H5 页面内部返回由 `history.back()` 处理」口径一致（SPA 若拦截 popstate 自行处理，属页面责任）。
- 导航栏返回键与系统返回键必须走同一逻辑（`WindowStack.onBackPressed()`），避免行为割裂。

## 验证

`assets/device/phase3-u04-07-back-goback-kept.png`：`返回键：栈=2｜可后退=true｜历史=1/2` → bridge-demo 回 pay-transit，窗口保留；单测 `NavBarPolicyTest` 14/14；自动用例 12/12。