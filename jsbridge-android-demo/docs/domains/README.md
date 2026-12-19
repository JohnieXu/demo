# 业务域导航

> 本文件是各业务域文档的索引。状态图例：✅ 已沉淀 · 🟡 契约/分析已沉淀，代码落地后补实 · ⬜ 待沉淀

| 域 | 状态 | 文档 | 说明 |
|----|------|------|------|
| JSBridge 通道 | ⬜ | - | 方案 A 契约、原生通道方法集、坐标口径、回调语义 |
| 宿主容器与安全 | ✅ | [README](./宿主容器与安全/README.md) · [唤端拦截 interceptUrls](./宿主容器与安全/唤端拦截-interceptUrls.md) · [窗口导航栏 hideBar/h5Title](./宿主容器与安全/窗口导航栏-hideBar-h5Title.md) | WebView 容器、窗口栈、域名白名单、注入时机、唤端拦截、暴露面控制（JSD-002 落地补实；JSD-003 导航栏 / 返回键 / edge-to-edge 补实） |

> 沉淀业务域请使用 SKILL `unsop-business-domain-documentation`。