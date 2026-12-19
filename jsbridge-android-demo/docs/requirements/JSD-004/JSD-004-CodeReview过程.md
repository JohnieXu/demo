# JSD-004 Code Review 过程

> 需求号：JSD-004 ｜ 日期：2026-12-19 ｜ 评审人：JohnieXu（AI 执行普通代码审查；人工闸门见 §5 / 置信度清单）｜ 输入：代码 diff、`JSD-004-编码完成报告.md`、`JSD-004-提测影响范围.md`、`开发方案.md` §6 基线表、`JSD-004-冒烟执行报告.md`
> 性质：对代码 diff、测试与方案落地一致性做一次普通代码审查；不重评已通过方案，不使用多角色 / 对抗 / 投票。

## 1. 审查规范来源（knowledge adapter: local）

| 来源 | 位置 / 版本 | 采用 |
| --- | --- | --- |
| 全局规范 §4~§6（L1，由 unsop-core/standards 同步进 `AGENTS.md`） | `jsbridge-android-demo/AGENTS.md` 全局规范段；2026-12-19 | 审查分级（critical 清零 / warning 说明）、人工评审关注点、AI 代码人工确认清单、安全基线 |
| 本仓项目约束 | `AGENTS.md` 契约关键约定 1~8 / 安全基线 / 目录与依赖规则 | 契约不动、`@JavascriptInterface` 不新增、日志脱敏、依赖边界 |
| 功能等价重构门禁 §6（Phase4） | unsop-core `references/equivalent-refactor-gate.md` §6 | 基线表 + 允许变化清单逐行核对四类证据 |
| 模块置信度闸门 | unsop-core `references/confidence-gate.md` | 阈值 0.8（Phase3 前置校验确定）、六维加权、直接判低规则 |

- 检索结果：本仓 `docs/` 无 `review-standard.md`，无 review MCP，无 native stack overlay（`primary=native` 无 overlay 可加载）→ 按全局规范「兜底」条款逐条手工自查；无规范冲突需裁决。
- 审查范围：已跟踪改动 13 个文件（+893 / −207，含文档）、新增 23 个 app 文件（2 Kotlin + 10 vector + 7 shape + 3 布局 + 1 colors + 测试）；`bridge/*` `window/*` `location/*` `log/StatusLog.kt` `assets/*` `build.gradle.kts` 零 diff（已 `git diff` 核实）。

## 2. 审查维度与结论

| 维度 | 检查项 | 结论 |
| --- | --- | --- |
| 正确性 / 方案落地 | TASK-V01~V05 代码落点与开发方案 §3 一致；复用决策表与实际组件一致（`MaterialCardView` / `Chip` / `MaterialButton` / `TextInputLayout` / `MaterialSwitch` / `NestedScrollView` / `BottomSheetDialog`）；新建资产均有「不适用」证据 | 通过 |
| 等价重构 | 基线表 14 行逐行核对：保持项零 diff；允许变化项与 §6 允许变化清单一一对应；四类证据（静态代码位置 / 请求「无接口改动」/ 运行时截图 + CDP + dump / 行为 JSD-003 AC 26 项）齐备 | 通过（结论列 14 行均为 `通过` / `已批准差异`） |
| 边界与异常 | `panelSubtitleFor` 的 `stack` 未初始化守卫；空 URL 简写返回空串；`renderLog` 的 `getChildAt(0)?.bottom` 空安全；`fabBadge` 仅在 `unreadCount > 0 && !isShowing` 显示；剪贴板失败 Toast 沿用；`onDestroy` dismiss 沿用 | 通过 |
| 并发 / 生命周期 | UI 更新均主线程（`appendStatus` 切主线程沿用）；档位 `onItemSelected` 异步守卫未改；`syncingPanel` 拦截 Switch 同步回调未改；Dialog 随 Activity 销毁 | 通过 |
| 安全 | 无新增 `@JavascriptInterface`；无凭据；日志脱敏链路未改；`UrlDisplay` 仅做展示字符串；拨号盘截图不入证据 | 通过 |
| 可维护性 | 死代码（`panelScroll` 属性）→ 已删（R-01）；注释解释 `scrollTo` 与 `focusableInTouchMode` 的原因；strings 格式串逐个核对（F-1 类缺陷） | 通过（修复后） |
| 无障碍 | 卡片可点击带文本；装饰图标 `contentDescription=@null`；FAB / 徽标 / 图标按钮 / 开关均有可读描述；Spinner 补 `contentDescription`（R-02） | 通过（修复后） |
| 资源 / 构建 | `themes.xml` 两属性 API 23+（minSdk 24）；shape 中主题属性 API 21+；`build.gradle.kts` 零 diff；APK 8.13MB | 通过 |
| 测试 | `UrlDisplayTest` 5/5 新增；既有 46 回归；真机 / 模拟器 / Small_Phone 走查；无 UI 自动化（与 JSD-002 / 003 同口径，计入置信度测试维度） | 通过 |

## 3. 发现与处理

| # | 级别 | 位置 | 问题 | 证据 | 影响 | 最小修复 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| R-01 | info | `MainActivity.kt` | `panelScroll: NestedScrollView` 属性在 F-3 最终修正后只赋值不读取（死代码） | `rg panelScroll` 仅剩注释引用 | 可维护性 | 删除属性 / 导入 / 赋值 | 已修复，构建 + 51/51 复测 |
| R-02 | info | `dialog_debug_panel.xml` `locationTier` | `Spinner` 无 `contentDescription`，标签为独立 `TextView` | TalkBack 读不出控件含义 | 无障碍 | 加 `android:contentDescription="@string/label_location_tier"` | 已修复 |
| R-03 | info | `bg_spinner_field.xml` | 单 item `layer-list` 多余嵌套 | 资源可读性 | 可维护性 | 改为单个 `<shape>` | 已修复 |
| R-04 | info | `dialog_debug_panel.xml` 根 | `focusableInTouchMode="true"` 无注释，易被误删 | 它负责开面板不自动聚焦输入框 / 不弹键盘 | 可维护性 | 补注释说明用途与 F-3 关联 | 已修复（注释） |
| R-05 | 观察项 | `activity_home.xml` Chips | `Chip.Suggestion` 自带描边，与设计稿无描边胶囊不同 | AC-19 走查差异 ① | 视觉 | 不改代码 | **已接受**（2026-12-19） |
| R-06 | 观察项 | `colors.xml` | `#1A21005D` 为 M3 基线 `onPrimaryContainer` 10% 透明的硬编码 | 主色沿用默认（PRD D7），主题不变 | 若日后换主题需同步 | 保留并注释 | 接受 |

- **critical 0 / warning 0 / info 4（均已修复）/ 观察项 2**；按全局规范「critical 必须清零」满足放行条件。
- 修复后复测：`assembleDebug` ✅、`:app:testDebugUnitTest` 51/51、真机开面板 / 切档位 / 返回键复测（`assets/device/phase4-01-panel-after-review.png`，FATAL 0）。

## 4. 等价重构审查（门禁 §6）

- 14 个等价单位均有明确终态（无「页面已创建」类占位）；新增 / 删除 / 改名 / 默认值 / 交互变化全部能指向 §6 允许变化清单或 PRD 决策（D-02~D-09）。
- 保持项（桥 / 窗口栈 / 白名单 / 注入 / `StatusLog` / 页面资源 / 导航栏语义 / 返回键 / 校验 / 档位守卫 / 未读规则）代码零 diff，行为由 JSD-003 AC 26/26 回归证明。
- 运行时与 Network 证据：本需求无网络请求（请求证据 = `build.gradle.kts` diff 为空 + 无接口调用改动）；运行时证据为真机 / 模拟器 / Small_Phone 截图 + CDP 测量 + dump；行为证据为 26 + 19 项操作结果。无「未验证」维度。

## 5. 全局规范 §5 AI 代码人工确认清单（待人工逐项确认，合并前）

- [ ] 复杂业务逻辑：本次无业务规则改动；`UrlDisplay.short` 为展示层纯函数（5 条单测）
- [ ] 边界与异常：`stack` 未初始化 / 空日志 / 空剪贴板 / 面板销毁 / 多窗口副标题前缀——均已在代码与真机覆盖
- [ ] 安全：无新增暴露面、无凭据、日志脱敏未改、拨号盘截图不入库
- [ ] 兜底冗余：`panelSubtitleFor` 的 `ifEmpty { defaultUrl }`、`getChildAt(0)?.bottom` 为必要空安全，无过度防御
- [ ] 副作用：核心模块零 diff；两处误操作（h5 仓 / 文档）已还原并记录

AC-19 四项走查差异（R-05 等）已人工接受（2026-12-19）。

## 6. 人工干预记录

| 时间 | 轮次 | 要点 |
| --- | --- | --- |
| 2026-12-19 | Phase3 | 「do phase3」连续执行；F-1~F-4 编码期自修 |
| 2026-12-19 | Phase4 | 「do phase4」授权；4 项 info 自修自测，无需人工裁决；规范来源无冲突 |
| — | 待办 | §5 清单 5 项 + AC-19 差异确认（人工） |