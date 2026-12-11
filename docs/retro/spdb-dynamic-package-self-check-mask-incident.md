# 浦发疗休养动态打包「旅客本人自动校验」线上故障复盘 + openapi 脱敏全量影响映射

> 归档时间：2026-12-10
> 仓库：`frontend/h5-journey-monorepo`（CTG 公司 GitLab，内网，本存档不含公司仓库链接密钥）
> 事件：2026-12-09 浦发疗休养动态打包填单页「当前已选火车票，本人旅客信息缺失」toast 全量误拦线上故障
> hotfix：`f82f29a3d`（分支 `hotfix/dynamic-package-self-check`，已合 master `5e933f81f`）
> 性质：复盘归档（分析成果沉淀），非待办任务文档

---

## 一、事故根因分析

### 1.1 结论摘要

> **直接根因：后端 `/recuperate/employee/get-basic` 对 `idCard` 字段单方面脱敏（前6后4中间星号，如 `421123********521X`），前端契约假设「完整非掩码」失效。`useSelfPassenger` 第①层「脱敏值 vs `/passenger/list` 明文 `identityNo` 全等比对」必然全量 miss → `passengerId` 恒落空 → 10-23 上线的前端火车拦截条件恒命中，所有已选火车票的用户提交填单时一律被 toast 误拦，功能不可用。**

### 1.2 故障链路时间线（已核实）

| 时间 | 事件 | commit |
|---|---|---|
| 2026-10-16 15:35 | 引入 `useSelfPassenger.ts` 三层兜底；第①层以 get-basic `idCard` 明文与 `/passenger/list` `identityNo` 明文全等比对取 `passengerId`。当时双向核实 get-basic 返回完整非掩码（类型注释写明「完整非掩码」） | 公司仓库 `b659600c8` |
| 2026-10-23 15:33 | F-c 裁决落地：填单页 onSubmit 增加前置拦截 `passengerId == null && store.trains.length > 0` → 本地 toast 拦截 | `21c50f029` |
| 后端某时点（前端不知情） | get-basic 的 `idCard` 被后端脱敏加固（后端仓库 `6b35f02cb`，2026-12-01，随渗透测试高危修复引入）。前端无变更通知，接口文档未覆盖 | 后端仓库 |
| 线上故障期 | 脱敏值与明文比对全量 miss → `passengerId` 恒落空 → 拦截恒命中 → 所有选火车的用户被误拦 | — |
| 2026-12-09 18:11 | hotfix：删除前端拦截，本人校验移交已上线的 createPackOrder 后端校验，前端 classifyError 通用透传业务错误 message | `f82f29a3d` |
| 2026-12-09 18:59（北京） | GitLab MR 合入 master | `5e933f81f` |

运行时旁证：get-basic 响应 logId `d8cba75f0ada4bbf` → `idCard="421123********521X"`；`/passenger/list` 响应 logId `7c6333ddc54749d3` → `identityNo` 明文。

### 1.3 根因分层

1. **直接根因（数据源契约变更未同步）**：后端对 get-basic 做脱敏加固属接口契约变更未通知前端。第①层匹配策略对数据形态高度敏感（明文全等比对），脱敏后静默失效，且 miss 时无告警/防线。
2. **触发器（用户可见故障点）**：F-c 拦截把两个不可区分的状态混为一谈——「第①层比对 miss」（识别数据源坏了）与「本人档案确实缺失」（业务状态）。代码只看 `passengerId == null`，未区分语义 → 脱敏后信号永远为真 → 全量误拦。
3. **深层原因**：第①层/第②层之间无 miss 率监控或一致性探测；get-basic 脱敏与 `/passenger/list` 明文同一用户体系两套数据形态，跨接口一致性无契约保障。
4. **附带隐性风险**：第②层兜底把脱敏 `idNumber` 照传 `createPackOrder`（`passengers[0].idNumber` 为打码值），因后端以自查为准未影响下单成败，但落库值可能为脱敏串（hotfix 已登记 AC-006 提测核对项）。

### 1.4 hotfix 评价与遗留项

- ✅ 删除前端拦截、校验下沉 createPackOrder 后端（后端持完整数据，不受脱敏影响），把「识别失败 ≠ 拦截」语义问题一并消除；
- ✅ 前端保留三层兜底结构（裁决 D1，供未来 get-basic 下发 `selfPassengerId` 或恢复明文后复用），最小改动；
- ⚠️ 遗留：`passengers[0].idNumber` 落库行为（AC-006）提测核对；第①层当前白跑一次比对 GET（成本可忽略，已知接受）。

### 1.5 分支同步情况（2026-12-10 处理记录）

- `origin/test` 与 `1004666-fjdx-wellness` 均不含 hotfix（test 最近同步 master 停在 12-02）→ **hotfix 对重构分支不生效，需 cherry-pick 同步而非重做**（两分支在这两个文件上内容一致，cherry-pick 零冲突，已本地预演验证）；
- 1004666 福建电信重构（wellness 薄壳化 + 单资源订单详情域挂载）**未触碰 dynamicPackage**（diff 为空），重构对象与团产品链路独立，hotfix 不受重构影响；
- 远端已有他人完成 `1004666-fjdx-wellness` → test 的合并（test `e12c74504`），本地未完成的 merge 放弃处理；
- 已生成 master → test 的一键创建 MR 链接（含标题/描述预填）。

---

## 二、get-basic 单接口影响面扫描（2026-12-10 第一轮）

扫描方法：全库检索接口全部前端调用点（24 处 API 定义 + 全部调用方），逐一追踪 `idCard` / `idCardWithOutLast4Digits` 消费方式，区分「逻辑比对 / 报文组装 / 表单回显 / 展示 / 与 idCard 无关」。`member/get-basic`（会员接口）及 icbc/abc/ctshk 包（不调用该接口）排除。

### 2.1 受影响清单（4 项）

| # | 级别 | 页面/功能 | 位置 | 消费方式 | 影响 |
|---|---|---|---|---|---|
| 1 | 🔴 阻断级（已修） | 动态打包填单页提交（选火车） | `domains/dynamicPackage/src/composables/useSelfPassenger.ts` 第①层 + `views/booking/index.vue` | idCard 明文与 `/passenger/list` identityNo 全等比对；miss → 前端拦截 | 全量 miss → 拦截全量误拦。master 已修；test/1004666 分支需 cherry-pick 同步 |
| 2 | 🟡 落库风险 | dynamicPackage 下单报文 | 同上第②层 | 脱敏 idCard 照传 `passengers[0].idNumber` | 后端自查不影响下单成败，但落库可能为脱敏脏值（AC-006 待核对） |
| 3 | 🟠 表单级·待后端确认 | 员工认证页（legacy + wellness 新链路） | `initData.idCard = res?.idCardWithOutLast4Digits`；提交拼接 `idCard: formData.idCard + formData.idCardLast4` | 表单形态由独立字段 `idCardWithOutLast4Digits`（前缀回显+只填后四位）决定 | 前端不消费 idCard 本身；若后端连 `idCardWithOutLast4Digits` 一并改造则回显前缀变脏、提交脏证号 → 后端清单确认未波及（见 §3），风险关闭 |
| 4 | 🟢 低（无差异） | 「我的-个人信息」证号展示（legacy + wellness） | `userInfo.idCard = desensitizeNumber(store.idCard)` | 二次脱敏展示：前3位+`****`+后4位 | 后端新脱敏保留前6后4，二次脱敏取 `slice(-4)` 仍是真实后4位 → 显示效果与原明文链路一致（如 `421****521X`），建议目测抽查 |

### 2.2 不受影响的消费点（9 类，人工对照确认用）

| 消费字段 | 页面/链路 |
|---|---|
| `cooperationChannel`（渠道识别/准入） | 浦发专区识别（legacy+domains 首页、spdbAwareShell、legacySpdbHomeJump）；下单渠道实时获取（product/bookingSubmission、legacy components/booking）；收银台大同渠道判定（domains/pay utils/channel、legacy cashierPay）；机票 publicEntry 渠道准入 |
| `recuperateEmployeeFlag`（认证分流） | wellness ManualLogin / LoginSelect / DatongTelecomEntry / XinGuoMaiEntry / FujianTelecomEntry；认证页实时化转发 |
| `availableTerminals`（终端拦截） | legacy + domains convalesce store getUerInfo |
| `allowance / leftAllowance / frozen / allowanceDetailBOList`（额度） | 专区首页、spdbHome、我的、额度卡片 |
| `customerServicePhone`（客服电话） | BookingSuccess / PaymentSuccess / SubmitSuccess / dynamicPackage orderDetail / PhoneContactModal / wellness main.ts |
| `travelExpirationStart/EndDate`（差旅有效期） | 门票 ticketDetail/ticketBooking 日历禁用、酒店 hotelDetail 日期钳制、机票/火车 DatePickerPopup + useAvailDate |
| `employeeName / mobile`（联系人回填） | 门票 B转C ticketBooking fetchEmployeeInfo（回填姓名/手机，不含证号） |
| dynamicPackage 员工摘要 | useAggregation.toEmployeeSummary（companyName/leftAllowance/customerServicePhone） |
| store 直赋 idCard 但无下游消费 | domains/product convalesceStore、domains/hotelResource pinia convalesce（仅灌库，全库无消费点） |

---

## 三、openapi 全量脱敏清单 → 前端影响点映射（2026-12-10 第二轮）

依据：后端《ctg-travel-openapi C 端接口近期脱敏改动梳理》（2026-12-10，扫描窗 2026-06-01~12-10）。
扫描方法：按后端 7 项清单逐一在前端定位 API 定义 → 调用方 → 字段级消费方式 → 影响分级。覆盖 5 个域 + 3 个包 + shared。

### 3.1 总览

| 后端清单项 | 脱敏状态 | 前端影响 | 结论 |
|---|---|---|---|
| ① `POST /recuperate/employee/get-basic` | idCard ✅ 生效 / mobile ⚠️ 临时放开 | 1 已修阻断 + 1 落库核对 + 2 处 mobile 待改造 | 核心影响面 |
| ② `POST /recuperate/employee/get-auth-info` | idCard ✅ 生效 / mobile ⚠️ 临时放开 | 认证页消费独立字段，不受影响 | 需后端书面闭环 |
| ③ `POST /reservation-order/detail` | contactPhone ✅ 生效（order 侧） | 详情页纯文本展示 | ✅ 无功能影响 |
| ④ `GET /resource/cruise/passenger/list` | ❌ 脱敏已移除（当前明文） | 明文回填/比对/写回 | ⚠️ 预警项 |
| ⑤ `GET /resource/train/account/query` | username 2026-03 已生效 | 布尔判断+展示 | ✅ 存量已兼容 |
| ⑥⑦ 日志脱敏（send/mobile-code、silent-login、LoginInfoInterceptor） | 仅日志 | — | ✅ 零影响 |

### 3.2 关键明细

**② get-auth-info（本轮新扫）**：认证页（legacy `certification/index.vue` + wellness 新链路同构页）身份证回显消费 `idCardWithOutLast4Digits`——该字段不在后端脱敏清单 → 表单形态与「前缀+后四位」拼接提交不受影响。`domains/hotelResource` 同名函数仅有定义无调用方（死代码）。唯一待闭环：向后端书面确认 `idCardWithOutLast4Digits` 未被波及。

**③ reservation-order/detail**：前端唯一落点 `domains/presale/src/views/appointmentOrderDetail/components/AppointmentOrderInfoCard.vue` 纯文本展示 `{{ data.contactPhone }}`（无拨号/复制）→ 显示形态从明文变 `138****5678`，无功能影响且更合规。`travelers[].identityNo`/`travelerPhone` 后端明文透传但前端 adapter 未消费（合规风险在后端侧）。

**④ 邮轮 passenger/list（预警项）**：当前明文，前端 `domains/cruiseDirect/src/views/passenger/list.vue:278`（desensitizeNumber 展示）、`:108/201`（明文 phone 选中态比对与回填）、`edit.vue:326/330/335/364/365`（明文回填→查重→保存写回 idCardNo/mobile）。**若后端未来恢复脱敏**：编辑页回填 `440102********1234` → 用户直接保存 → 星号脏证号写回旅客档案（与本次同型故障）。建议前端做防御：编辑回填时检测含 `*` 即置空要求重填。

**⑤ 12306 账号查询（username maskIdentifierV2，2026-03 已生效）**：trainResource + legacy 的 orderFill/PassengerSelect「已登录布尔判断」（`res?.username ? true : false`，非空判断兼容脱敏值）；myPage 展示（脱敏展示合理）；`orderFill/index.vue:1232`（legacy :1222 同构）下单报文 `userName: userStore.username` 为存量形态已运行 9 个月——低优先级向后端确认下单侧不消费明文账号比对即可关闭。

### 3.3 入参行为变化（后端 @Deprecated，全接口适用）

`get-basic`/`get-auth-info` 请求体 `memberId`/`mobile` 已被后端忽略（查询主体收敛为仅登录态，防按手机号反查他人）。前端传参照旧无害、行为等价：认证页 `getEmployeeBasicInfoNoAuth({ mobile })` 实际已按登录态查本人，无功能影响；**前端不允许再新增「按手机号查他人」用法**（已失效）。

---

## 四、前端行动清单

| 优先级 | 事项 | 说明 |
|---|---|---|
| P0 | master → test MR 同步 hotfix（链接已给用户，本地演练零冲突） | 消除 test 环境存量误拦 |
| P0 | 向后端要一句确认：`idCardWithOutLast4Digits` 未被脱敏波及 | 关闭认证页风险项 |
| P1（后端在等我们） | **门票联系人手机号改造**：`packages/legacy-app/src/ticketResource/pages/ticketBooking/index.vue:651` 明文回填 `contactPhone.value = res.mobile` 改为「旅客列表获取 or 用户手输+校验」 | 后端 mobile 脱敏临时放开即为此处（代码留 FIXME）；改完通知后端恢复 get-basic/get-auth-info 的 mobile 脱敏 |
| P1 | `useSelfPassenger` 第②层 `phone` 兜底同步改造（basic.mobile 含 `*` 时不传） | 与上一项同批发布 |
| P1 | 防御性工具与单测：`isMaskedIdCard()` 判定（含 `*` 不参与全等比对、短路走兜底 + console.error 上报带 logId）；`matchSelfByIdCard`/`desensitizeNumber` 补脱敏值输入单测 | 锁死「脱敏静默 miss」故障模式 |
| P1 | 修正过期契约注释：`domains/dynamicPackage/src/api/employee.ts` idCard「完整非掩码」注释改脱敏现状；legacy pinia/convalesce.js、product/hotelResource store 同理 | 防止 AI/后续开发踩同坑 |
| P2 | 邮轮编辑页防脱敏值写回（回填含 `*` → 置空） | 一次做掉未来风险 |
| P2 | 接口入参清理：get-basic/get-auth-info 传参 memberId/mobile 标注弃用，禁止新增依赖 | 随本次改造顺手处理 |
| P2 | 敏感字段消费台账沉淀到公司仓库 docs/domains/（接口→字段→消费点→影响分级→处置） | 后端清单变更时按模板快速映射 |

## 五、人工验证步骤（回归检查单）

1. **响应形态**：DevTools 看 `get-basic`：`idCard=440102********1234` 形态 + `mobile=明文`（临时放开状态）；`get-auth-info`：`idCardWithOutLast4Digits=前14位+****` 形态；
2. **动态打包**：选品含火车 → 填单页提交 → 无「本人旅客信息缺失」toast（test 环境依赖 MR 合入后构建）；
3. **AC-006**：抓 `createPackOrder` 报文核对 `passengers[0].idNumber`，找后端确认落库值与下游履约消费；
4. **门票 B转C 下单**：疗养入口进门票预订 → 联系人手机号正常回填（当前明文）→ 下单成功（mobile 恢复脱敏后此项转为重点回归）；
5. **认证页**：已认证/未认证两形态回显正常（前缀无星号段异常）、完整认证流程通过（legacy 小程序 + wellness 新链路各一遍）；
6. **presale 预约单详情**：联系人电话显示 `138****5678`（可接受）；
7. **12306**：火车填单页已登录判断正常、我的页账号展示正常、火车下单成功；
8. **个人信息页**：身份证显示 `421****521X` 形态，与历史截图对比无差异。

---

*本档案由 OpenHands 会话整理归档（2026-12-10），分析基于公司 GitLab 仓库 master `5e933f81f` 与后端脱敏清单原文；公司仓库相关路径均已保留原文。*
