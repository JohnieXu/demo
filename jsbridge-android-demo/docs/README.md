# jsbridge-android-demo docs

需求档案（定稿，unsop 产物）：

- [`requirements/JSD-005/`](./requirements/JSD-005/)（2026-12-31，对外方案 v3 新增能力接入：getSystemBarHeight / setSystemBarStyle + 容器形态 A/B）
  - `PRD.md` / `JSD-005-需求分析.md` — Phase1（契约源：h5-journey-monorepo《电信APP能力接入方案-对外v3.md》origin/master 只读；用户单轮全链路授权）
  - `开发方案.md` — **定稿**（SystemBarController 总体设计、TASK-V01~V07、验证矩阵）；`REASONING.md` / `进度.json`
  - `JSD-005-编码完成报告.md` / `JSD-005-冒烟执行报告.md` / `JSD-005-提测影响范围.md` — Phase3（本机 Android Studio 工具链：模拟器 API 37，自动冒烟 15/15 × A/B 两形态，桥值与 CSS env() 一致性 24/24，`assets/` 13 截图 + UI dump）
  - `JSD-005-CodeReview过程.md` / `JSD-005-模块置信度清单.md` — Phase4（critical 0 / warning 0；置信度高 12 / 低 0）
  - `JSD-005-研发报告.md` — Phase5（集成验收：通过；`runtime-smoke: none`，Phase6 不适用）
- [`requirements/JSD-004/`](./requirements/JSD-004/)（2026-12-19，入口选择页与调试面板 UI 重设计：Material 3 对齐 · 功能等价）
  - `PRD.md` / `JSD-004-需求分析.md` — Phase1 输入（含后端资料准入清单与豁免记录）
  - `开发方案.md` — **定稿**（Phase2 准入门禁、等价重构基线表 14 行 + 允许变化清单、TASK-V01~V05、排期、风险、评审记录）；`REASONING.md` / `进度.json`
  - `JSD-004-编码完成报告.md` / `JSD-004-冒烟执行报告.md` / `JSD-004-提测影响范围.md` — Phase3（回归 JSD-003 AC-1~26 + 本期 AC-1~19；真机 Redmi K30 + 模拟器 API 36 + Small_Phone，`assets/`）
  - `JSD-004-CodeReview过程.md` / `JSD-004-模块置信度清单.md` — Phase4（critical 0；置信度高 7 / 低 0）
  - `JSD-004-研发报告.md` / `JSD-004-人工干预汇总.md` / `JSD-004-知识资产候选清单.md` — Phase5（集成验收：有条件通过；`runtime-smoke: none`，Phase6 不适用）
- [`requirements/JSD-003/`](./requirements/JSD-003/)（2026-12-19，容器页调试区弹层化 + pushWindow 导航栏）
  - `PRD.md` / `JSD-003-需求分析.md` — Phase1 输入（含后端资料准入清单与豁免记录）
  - `开发方案.md` — **定稿**（Phase2 准入门禁、TASK-U01~U07、等价基线表、排期、风险、评审记录）
  - `REASONING.md` / `进度.json` — 决策记录与任务进度
  - `JSD-003-编码完成报告.md` / `JSD-003-提测影响范围.md` — Phase3
  - `JSD-003-冒烟执行报告.md` / `assets/`（模拟器 + `device/` 真机）— 模拟器 API 36 + 真机 Redmi K30 回归（AC 26/26）
  - `JSD-003-CodeReview过程.md` / `JSD-003-模块置信度清单.md` — Phase4（critical 0；置信度高 10 / 低 0）
  - `JSD-003-研发报告.md` / `JSD-003-人工干预汇总.md` / `JSD-003-知识资产候选清单.md` / `JSD-003-提测影响范围.md`（§八 集成验收：有条件通过）— Phase5
- [`requirements/JSD-002/`](./requirements/JSD-002/)（2026-12-19，双入口 + 12 项桥能力 + 窗口栈 / 唤端拦截）
  - `PRD.md` / `JSD-002-需求分析.md` — Phase1 输入（含后端资料准入清单与豁免记录）
  - `开发方案.md` — **定稿**（Phase2 准入门禁、TASK-D06~D10 人机拆分、等价基线表、排期、风险、评审记录）
  - `REASONING.md` / `进度.json` — 决策记录与任务进度
  - `JSD-002-联调清单.md` — 电信 H5 联调入口的操作与验收清单
  - `JSD-002-不支持能力清单.md` — 12 项支持 / `pay`·`tradePay` 不支持 / demo 级说明
  - `JSD-002-编码完成报告.md` / `JSD-002-提测影响范围.md`（含 §八 集成验收结论）— Phase3
  - `JSD-002-CodeReview过程.md` / `JSD-002-模块置信度清单.md` — Phase4（critical 0；高 15 / 低 0）
  - `JSD-002-研发报告.md` / `JSD-002-人工干预汇总.md` / `JSD-002-知识资产候选清单.md` — Phase5（有条件通过）
  - `JSD-002-冒烟执行报告.md` — 真机（Redmi K30）冒烟与联调清单执行（2026-12-19；证据 `assets/device/`）
  - `assets/` — 模拟器冒烟截图与 logcat（真机证据待 `assets/device/`）
- [`requirements/JSD-001/`](./requirements/JSD-001/)（2026-11-28，单入口 6 方法首版）
  - `PRD.md` / `JSD-001-需求分析.md` / `开发方案.md` / `REASONING.md` / `进度.json` 及 Phase3~6 产物

业务域：[`domains/README.md`](./domains/README.md)（宿主容器与安全 · 唤端拦截 interceptUrls）。
构建与本机环境（**含 `GRADLE_USER_HOME` 等必踩坑**）见 [`BUILD.md`](./BUILD.md)。

> 契约真源在仓外（h5-journey-monorepo《电信APP能力接入方案-对外v2.md》），本仓只引用不复制。
