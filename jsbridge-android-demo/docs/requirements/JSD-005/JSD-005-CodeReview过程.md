# JSD-005 CodeReview 过程（Phase4）

> 审查基准：`AGENTS.md` 全局规范段 §2~§7（L1）+ 本仓「契约关键约定 / 域名白名单 / 密钥与安全」+ v3 契约原文
> 审查方式：无 review MCP / 无 `docs/review-standard.md` / 无 native overlay → 逐条手工自查（knowledge adapter: local），与 JSD-002~004 同口径
> 日期：2026-12-31 ｜ 审查人：AI 自查（owner 授权单轮全链路；§5 人工确认清单见文末）

## 一、审查范围

19 个变更文件 + 新增 `SystemBarController.kt`（共 +414/−60，含文档）；重点：新增 `@JavascriptInterface` 暴露面、insets 消费/透传语义、页面 JS、字符串资源。

## 二、逐项检查

| # | 检查项（依据） | 结论 |
| --- | --- | --- |
| C-1 | 方法集与 AGENTS.md / 开发方案同步（本仓约定） | ✅ BridgeConfig / loader / AGENTS / ARCHITECTURE 四处一致（14 项） |
| C-2 | 未登记方法不得出现（§4.7-4） | ✅ 用例 01 断言 keys=14 且无泄漏；pay / tradePay 仍回 method not implemented（用例 09 回归通过） |
| C-3 | 回调必达且只达一次（§二） | ✅ 两方法所有分支（成功 / -3 / 异常 catch）均 deliver；getSystemBarHeight 无失败分支（纯读值）；loader settle 幂等 |
| C-4 | JavaBridge 线程 → UI 切主线程（retro） | ✅ setSystemBarStyle 在 mainHandler.post 内操作 window；getSystemBarHeight 只读 @Volatile 值（线程安全）后经 deliverOnMain |
| C-5 | 窗口销毁后迟回调不触碰 WebView（F-1 口径） | ✅ 沿用 BridgeWindow.destroyed 丢弃机制（本期未新增异步延迟路径） |
| C-6 | 入参校验显式 -3（§4.6 + 本仓纪律） | ✅ BridgeParams.systemBarStyle；4 个单测覆盖 |
| C-7 | 日志脱敏（全局 §6） | ✅ 新增日志仅方法名 / dark 布尔 / 高度 dp 数值（非敏感）；不落 URL query / 用户数据 |
| C-8 | addJavascriptInterface 暴露面（本仓安全基线） | ✅ 每窗口一个 `__amapNative` 实例机制不变；新增 2 方法均在登记清单内 |
| C-9 | 域名白名单不受影响 | ✅ 白名单零改动；file:// 导航仍被拦截（R-6）；demo.local 仅 DEBUG |
| C-10 | insets 语义（§4.5 一致性） | ✅ A 消费 / B 透传同源；冒烟两形态 0/0 与 24/24 双向核验 |
| C-11 | 数值非负与上限（§4.5「0 或正数」） | ✅ pxToDp 对 px≤0 / density≤0 回 0；单测覆盖 0 值形态 |
| C-12 | 等价重构纪律（JSD-004 基线零回归） | ✅ A 形态像素对照（jsd005-02 vs jsd005-12）与 JSD-003 容器 bounds 一致；v2/v1 十二方法用例 01~12 两形态全过 |
| C-13 | 过度防御检查（最小化设计） | ✅ 无多余 try-catch（仅沿既有模式）；setSystemBarStyle 不做状态还原（R-4）；B 形态不持久化 |
| C-14 | 需求范围外公共逻辑误改 | ✅ NavBarPolicy / StatusLog / 定位 / 拦截逻辑零触碰；改动全部在 JSD-005 影响面清单内 |
| C-15 | 提交规范（全局 §2） | ✅ Conventional Commits scope=jsbridge；一次提交一件事（feat 与 docs 分离或单 feat 含档案——见研发报告提交策略） |

## 三、发现与处置

| # | 级别 | 发现 | 处置 |
| --- | --- | --- | --- |
| R-01 | info | `strings.xml` 新增 / 修改行缩进 2 空格，与文件既有 4 空格不一致 | **已修复**（统一 4 空格）+ 重新构建通过 |
| R-02 | info（保留） | `test.html` body padding 以两条规则表达（`padding:12px` 后接 `padding-top/bottom` 覆盖） | **保留**：CSS calc+env 为加载期兜底、JS 为桥值精调，分层是有意设计；已加注释 |

**critical 0 / warning 0 / info 2（1 修复 1 豁免）**

## 四、复测

R-01 修复后：`assembleDebug` ✅ + `testDebugUnitTest` 57/57 ✅；模拟器快速复验（形态 A 布局像素 / 自动用例抽测 01/23/24/25）✅。

## 五、AI 代码人工确认清单（全局 §5，提请 owner 知悉）

- [x] 复杂业务逻辑：对照 v3 契约原文逐条核对（编码报告 §三符合性表）；
- [x] 边界与异常：insets 未派发（0 值）、density 非法（回 0）、paramsJson 空 / 非法（-3）、窗口销毁迟回调（丢弃）——均有断言或沿用既有机制；
- [x] 安全：新增方法暴露面已登记；无敏感信息入日志；白名单零改动；
- [x] 兜底冗余：无无意义 try-catch；无未使用的状态还原；
- [x] 副作用：monorepo 与其他子项目零改动（git 状态核验）；
- [ ] **owner 复核建议项**：B 形态 FAB 与手势条重叠的视觉容忍（编码报告 §四-2）；真机（Redmi K30，Android 12）复验待设备连接。
