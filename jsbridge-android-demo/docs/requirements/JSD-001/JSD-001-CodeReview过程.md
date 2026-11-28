# JSD-001 CodeReview 过程（Android 宿主）

> 需求号：JSD-001 ｜ 子域：S0 ｜ 阶段：unsop Phase4 代码评审 ｜ 评审时间：2026-11-28
> 评审人：AI（研发角色，小需求单人全流程）｜ 评审对象：JSD-001 Phase3 全部代码产物 + 测试 + 方案落地一致性

## 一、审查规范来源（knowledge adapter）

| 项 | 内容 |
| --- | --- |
| knowledge-adapter | `local`（`AGENTS.md` Stack Overlay 声明）→ 从本仓 `docs/` 与 `AGENTS.md` 读取当前生效规范 |
| 当前生效审查规范 | `jsbridge-android-demo/AGENTS.md` 全局规范段 §4「代码审查标准」、§5「AI 生成代码的人工确认清单」、§6「安全基线」；该段由 `unsop-core/standards/global-standards.md` 经 `unsop-sync-global-section.mjs` 于 2026-11-28 注入（同步结果已校验） |
| 项目附加约束 | `AGENTS.md` 第二节：JSBridge 契约 5+1、回调必达、坐标口径（GCJ-02 浮点度数、≤6 位小数、禁 ×10⁶）、域名白名单、密钥不入库 |
| 版本状态 | 全局段与仓库 `AGENTS.md` 一致（2026-11-28 注入，当日生效） |
| 缺口声明 | 仓库内**无独立 `docs/review-standard.md`**（已检索确认），故以 `AGENTS.md` 全局段 §4/§5/§6 作为当前生效审查规范；建议后续在仓库补 `docs/review-standard.md`（见 §五 待办） |
| stack overlay 审查维度 | `primary: native`（overlay 二期提供，无栈特化审查维度可注入）→ 仅执行 core 通用维度 |

## 二、审查维度（取自 §4 规范）

1. 业务正确性；2. 边界与异常；3. 安全；4. 可维护性；5. 方案落地一致性（对照 `开发方案.md` §5 契约逐条）；6. 格式（交由 lint/编译器，本仓无 lint 门禁 → 以 Kotlin 编译告警替代）。

## 三、发现与修复结果

| # | 位置 | 问题 | 依据 | 级别 | 修复 | 复测 |
| --- | --- | --- | --- | --- | --- | --- |
| F-1 | `bridge/AmapJsBridge.kt` | 日志直接输出 `setClipboard` 的剪贴板内容与 `makePhoneCall` 的号码全文，属敏感数据落日志 | 全局规范 §6「日志与错误信息不得输出敏感数据」 | **重要（安全）** | 改为 `setClipboard {text: <27 chars>}` / `makePhoneCall {number: <present>}`，只记长度/存在性 | ✅ 编译通过；logcat 复跑确认脱敏生效（smoke-10-regression.png） |
| F-2 | `location/AmapLocationProvider.kt` | SDK 存在但迟迟不返回定位时**没有任何回调**，违反「回调必达」硬契约 | 开发方案 §5.1 回调必达；`AGENTS.md` 第二节 | **重要（契约）** | 增加 3.5s 超时兜底（`AMAP_LOCATION_TIMEOUT`），与 `settled` 单次守卫合并 | ✅ 编译通过；当前 SDK 缺席路径（AMAP_SDK_NOT_PRESENT）复测通过 |
| F-3 | `location/CoordinateConverter.kt` | WGS84→GCJ02 转换**中国境内偏移分支未被数值验证**：模拟器默认定位在美国（境外走 `outOfChina` 原值返回），`adb emu geo fix` 注入的境内坐标未在 4s 内送达监听器 | 开发方案 §5.3 坐标口径；AC-4 后半依赖此算法 | **重要（正确性）** | 保留实现并如实标注验证缺口：列入低置信模块，转人工确认；建议补 JVM 单元测试用已知点校验偏移量 | ⚠️ 未能自动化验证，转 F-6 人工项 |
| F-4 | `MainActivity.kt` | 切换定位档位时未释放旧 `LocationProvider`，可能残留定位监听与延迟回调 | 全局规范 §5「副作用」/「边界与异常」 | 一般 | 切换前调用 `locationProvider.release()` 注销监听 | ✅ 编译通过；档位切换复测正常 |
| F-5 | `assets/loader.js` | 定位超时时 JS 兜底返回 `{code:-2}`，与契约「定位失败必须是 `{error:"1"}`」不符（编码阶段自检发现，评审复核确认） | 契约 §4.2 回调参数 | **重要（契约）** | 兜底改为 `{error:'1', errorMsg, longitude:null, latitude:null}`；原生超时收紧至 3.5s 优先返回 | ✅ SMOKE-03 超时场景复测：`{"error":"1","errorMsg":"LOCATION_TIMEOUT: …"}`，3514ms |
| F-6 | `location/CoordinateConverter.kt`（同上 F-3） | 境内偏移数值未验证 → **直接判低置信**（置信度规范：关键逻辑缺测却提测） | 置信度规范「直接判低规则」 | 阻塞级（仅限该模块） | **2026-11-28 已闭环**：新增 `CoordinateConverterTest`（JVM 单测 6/6 通过），与独立实现的公开规范算法逐位交叉核对（天安门/上海/厦门三组点），境外原值、结果≠输入、确定性、6 位小数四类断言全通过 | ✅ 已闭环，置信度 0.68 → 0.93（免人工） |
| F-7 | `MainActivity.kt` | `onBackPressed()` 已废弃（编译告警 2 条） | 编译告警 | 提示 | demo 保留（minSdk 24 + 无 androidx activity 依赖）；记录待办 | 记录不修 |

**审查维度逐项结论**

- 业务正确性：6 方法的入参/回调/载荷形态与 `开发方案.md` §5.2 逐条一致；`makePhoneCall` 兼容 `{number}` 与裸字符串；`getSystemInfo` 兼容两参/三参形态 —— 通过。
- 边界与异常：非法参数（code -3）、未实现方法（code -1）、定位失败（error "1"）、超时（error "1"/code -2）、原生异常（code 1）均有回调；无静默路径 —— 通过（F-5 修复后）。
- 安全：白名单拦截生效；`addJavascriptInterface` 暴露面已收敛到白名单页面并写入风险清单；日志脱敏（F-1 修复）；无密钥入库；`local.properties` 已 gitignore —— 通过（demo 级安全，已在不支持能力清单 §四标注生产建议）。
- 可维护性：分层清晰（bridge / location / 容器）、零三方依赖、契约常量集中在 `BridgeConfig`、算法与通道分离 —— 通过。
- 方案落地一致性：§7.1 代码落点与验证结果已回写开发方案；5 项实现细化全部披露 —— 通过。
- 格式：以 Kotlin 编译告警替代 lint（仅 2 条废弃 API 告警，无 error）—— 通过（F-7 记录）。

## 四、人工干预记录

| 次 | 场景 | 结论 |
| --- | --- | --- |
| 1 | 规范来源缺失独立 `docs/review-standard.md` | 以 `AGENTS.md` 全局段 §4/§5/§6 为当前生效规范（该段即团队审查规范本体），缺口登记待办，不阻断评审 |
| 2 | 阈值确认 | 沿用 Phase3 事先确定的 0.8，未事后调低；本需求无资金/合规/隐私敏感面，不上调 |
| 3 | 冲突裁决 | `AGENTS.md` 第二节（5+1 方法集等）严于全局段，无冲突 |

## 五、待办与人工确认项

1. ~~**F-3/F-6 坐标转换境内偏移未数值验证**~~ → **已闭环（2026-11-28）**：新增 JVM 单测 `CoordinateConverterTest`（6/6 通过），与独立实现逐位交叉核对；真机室内 GPS 无定点不再构成阻塞。
2. **高德 SDK 接入路径未验证**（`AmapLocationProvider` 反射路径）→ key 就绪后真机验证，当前仅验证 SDK 缺席降级路径。
3. **仓库缺 `docs/review-standard.md`** → 建议补齐，使后续需求可按规范路径直接读取（与 TODO-001/TODO-002 同属流程基建待办）。
4. **自测页视觉走查**（普通无稿模式）→ 人工确认是否需对齐高德「环境能力测试」页形态。
5. **DEBUG 额外放行 `es.amap.com`** → 人工确认保留（生产形态不受影响）。

## 六、评审结论

- 修复后重跑：编译 `BUILD SUCCESSFUL`；模拟器回归 8 个自动用例全 PASS（`assets/smoke-10-regression.png`）；跨域注入存活复测通过。
- **放行**：除 `AmapLocationProvider.kt`（高德 SDK 路径，key 未就绪）需人工 sign-off 外，其余模块免人工 sign-off。
- 未决阻塞：无（低置信模块不阻塞整体收口，但需在研发报告中显式标注）。