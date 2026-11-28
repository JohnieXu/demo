# JSD-001 REASONING：决策与推理记录

> updated: 2026-11-28

## 需求理解

为 1004666 用车链路（高德打车 H5 宿主能力）与专区 H5 的 `window.JSBridge` 调用提供联调工具。本质：在电信 APP 就绪前，自建最小 WebView 宿主验证"方案 A 契约"端到端可用，并产出电信可参考的最小实现。

## 关键决策

1. **契约对齐方案 A**：demo 实现的方法契约与《电信APP能力接入方案-对外》§四及高德文档逐字一致（`call(name,params,cb)`、回调必达、`JSBridgeKeys`、loadJSBridge 页面侧挂载）。理由：联调结论才能直接迁移到电信实现，避免"demo 一套、线上一套"。
2. **通道选型 addJavascriptInterface**：官方推荐、类型安全（@JavascriptInterface）、可同步传参；URL scheme 拦截留作备选（老系统兼容场景）。门面每次 `onPageStarted` 注入（文档级生命周期），通道注册一次（WebView 实例级生命周期）。
3. **定位三档抽象**：高德 SDK（GCJ-02 免转换，最优但依赖 key）/ 系统 LocationManager（无 key 但 WGS-84 需转 GCJ-02）/ mock 固定坐标（链路兜底）。理由：key 申请是外部等待，不能阻塞开发；同时覆盖"无网无 key"演示场景。
4. **坐标口径统一浮点度数**（2026-11-28 h5 侧决策继承）：≤6 位小数为上限非定长、禁止 ×10⁶；×10⁶ 仅为中旅 Flutter 桥内部格式，与 demo 无关。
5. **域名白名单为安全硬要求**：`addJavascriptInterface` 对 WebView 内所有页面可见，必须 `shouldOverrideUrlLoading` 拦截非白名单导航。
6. **工程落点 johniexu-demo**：个人 demo 集合仓（primary=none 多栈约定），与 lynx-android-demo 并列；h5 侧方案文档不再保留（已迁移并定稿于此）。
7. **需求号 JSD-001**：个人 demo 仓局部编号（沿用 LXD-001 先例：子项目级 `docs/requirements/`），非需求系统正式编号。

## 门禁与降级记录

- 后端开发方案：豁免（纯本地工具无后端，2026-11-28 owner 确认）；
- API 文档：READY（对外接入方案 + 高德文档）；
- 开发模板：EXCEPTION——unsop 0.2.1 缓存无 templates 与 validate 脚本，按 LXD-001 先例结构编制 + 人工核对（TODO-002 登记于 `lynx-demo/docs/retro/unsop-process-todos.md`）。

## 风险预判

见开发方案 §9；最高优先：注入竞态（联调验证 + shouldInterceptRequest 备选）与白名单遗漏（AC-1 拦截用例覆盖）。