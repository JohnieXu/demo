# 唤端拦截 interceptUrls（pushWindow）

> owner: JohnieXu
> updated: 2026-12-19
> related: ../宿主容器与安全/README.md, ../../ARCHITECTURE.md
> 来源：h5-journey-monorepo《电信APP能力接入方案-对外v2.md》§4.3（`pushWindow` 入参）/ §5.1（scheme 唤端放行）——契约真源在仓外，只引用不复制。
> 状态：**已落地**（JSD-002 Phase3，2026-12-19）：契约分析 + demo 实现约定 + 运行时事实；代码入口见文末。

## 一句话

`interceptUrls` 是「唤端 URL 前缀白名单」：告诉原生容器，在这次 `pushWindow` 新开的 WebView 里，凡是导航目标以这些前缀开头（`weixin://…`、`alipays://…`），**不要当网页加载，而是取消加载、把完整 URL 交给系统（`Intent.ACTION_VIEW`）去唤起对应 APP**。它不是页面域名白名单（那是宿主自己的安全策略），也不是支付参数。

## 为什么需要它

- 微信 H5 支付 / 支付宝 WAP 支付的中转页，最终都靠「跳 scheme」把用户带进微信 / 支付宝 APP。
- 系统浏览器天然处理 scheme 唤端，但 **WebView 默认不处理自定义 scheme**：遇到 `weixin://` 直接报 `ERR_UNKNOWN_URL_SCHEME`、白屏卡死，APP 不会被拉起。
- 所以必须由原生容器在 `shouldOverrideUrlLoading` 这个钩子里截住这些 URL 并代为唤端——这就是 `interceptUrls` 的全部意义。

## 为什么由 H5 传入而不是原生写死

- 各渠道 scheme 不同：微信 `weixin://`；支付宝 `alipay://` / `alipays://`；兜底还有 `sms:` / `tel:`；后续新渠道只需传新前缀。
- 调用方（我方收银台）最清楚当前走哪种支付、要不要唤端；电信原生只需做**通用前缀拦截**，一次实现覆盖所有渠道，不必理解支付业务。
- `[]` 可显式关闭拦截（纯网页内完成的支付 / 调试对比）；默认值 `["alipay","weixin","sms","tel"]` 覆盖主流场景。

## 取值语义（v2 §4.3）

| 入参形态 | 行为 |
| --- | --- |
| 未传 / `null` | 取默认 `["alipay","weixin","sms","tel"]`（`alipay` 前缀同时匹配 `alipay://` 与 `alipays://`） |
| 传入数组 | 以该数组为准，按 `url.startsWith(prefix)` 匹配，命中任一项即拦截 |
| 空数组 `[]` | 不启用自定义前缀拦截（scheme 跳转按普通 URL 处理 → WebView 加载失败、不唤端） |
| 非数组非空（契约外） | demo 按 `code:-3` 参数错误拒绝开窗（JSD-002 决策，便于暴露契约违规） |

## 完整生命周期

```mermaid
sequenceDiagram
  participant H as 我方收银台 H5（原窗口）
  participant N as 原生容器（窗口栈）
  participant W as 新窗口 WebView（支付中转页）
  participant S as 系统 / 微信 / 支付宝 APP
  H->>N: JSBridge.call('pushWindow', { url, headers, interceptUrls, closeWhenLaunch }, cb)
  N->>N: 新建窗口并记录本窗口拦截配置
  N-->>H: cb({ code: 0 })（开窗即回调，不代表支付结果）
  N->>W: loadUrl(url, headers)（headers 仅首次加载附加）
  W->>N: 页面脚本触发 location.href = 'weixin://wap/pay?…'
  N->>N: startsWith 命中前缀 → 取消本次加载（return true）
  N->>S: 异步 startActivity(ACTION_VIEW, url)
  alt 唤端成功 且 closeWhenLaunch=true
    N->>N: 异步关闭新窗口（同一窗口只关一次）→ 回原收银台
  else 唤端失败（未安装）
    N->>N: Toast「未安装对应应用或无法唤起」，窗口保留
  end
  H->>H: 用户回前台后查单，支付结果以我方后端为准
```

## 与 closeWhenLaunch 的关系

`closeWhenLaunch`（可选，默认 `false`）：新开的 H5 中转页内通过 scheme **成功唤起外部 APP 后**，是否自动关闭这个由 `pushWindow` 新开的 WebView。`true` → 关窗回原收银台；未传 / `false` → 保留中转页（用户从微信返回时仍停在中转页，可由页面自己 `popWindow`）。

## demo 实现约定（JSD-002 定稿）

1. **顺序硬约束**：主框架导航先判本窗口 `interceptUrls` 前缀 → 再对 http/https 做白名单校验 → 其余未命中的非 http(s) scheme 拦截并记日志。顺序反了 scheme 会被白名单先吞掉。
2. **按窗口独立配置**：`pushWindow` 新窗口取传入值（默认四前缀）；**根窗口（自测页 / 联调入口）也挂默认前缀、`closeWhenLaunch=false`**，使 v2 §5.1 的 `tel:` / `weixin://` / `alipays://` 放行在容器级生效——H5 拨号桥不可用时 `window.open('tel:…')` 兜底可直接拉起拨号盘。
3. **只处理主框架**（`request.isForMainFrame`），iframe 内跳转不拦截。
4. **异步**：唤端与自动关窗都 post 到主线程下一轮，不在 `shouldOverrideUrlLoading` 回调里同步销毁 WebView（v2 §5.1 明确要求）；同一窗口自动关窗只执行一次。
5. **失败**：`ActivityNotFoundException` → Toast 提示，窗口保留，允许用户返回原收银台重试。

## 边界与禁区

- 唤端成功 ≠ 支付成功；原生不回传支付结果，不解析 / 不改写支付链接与参数。
- 未命中的普通 http(s) 跳转直接放行，勿拦截后重复加载（避免 `location.replace` 中转页反复跳转）。
- 拦截范围仅限配置了该前缀的窗口，不影响其他窗口。

## 待核实

- 支付中转页及重定向域名（双方按环境确认后补进 `PAGE_WHITELIST`）。
- 微信 H5 支付首次请求 `Referer` 各环境取值（demo 仅透传并记录，不校验）。
- 真机已装 / 未装微信、支付宝时 `startActivity` 的实际结果与回前台行为。

## 运行时事实（JSD-002 模拟器实测，2026-12-19）

- **顺序验证**：`interceptUrls` 为默认前缀时，`weixin://` 在新窗口命中「唤端拦截」并异步唤端；`interceptUrls:[]` 时同 URL 落到「⛔ 未放行 scheme：weixin」且不唤端（窗口保留）。
- **自动关窗成功路径**：模拟器未装微信走失败口径（Toast + 保留窗口）；用 `interceptUrls:['tel']` + `closeWhenLaunch:true` 验证了 `tel:` 唤端成功后**自动关窗一次**（窗口栈 2 → 1）。
- **`headers` 透传证据**：`shouldInterceptRequest` 读到的真实请求头包含 `Referer`，但 WebView 将自定义 `Referer` 精简为 **origin**（`https://ts-h5.ourtour.com/h5-wellness/` → `https://ts-h5.ourtour.com/`）；微信 H5 支付校验的是域名，预期满足，联调时核实。
- **`window.open`**：未启用 `setSupportMultipleWindows` 时为同窗口导航，不会新开窗口。
- **线程**：`shouldInterceptRequest` 与 `@JavascriptInterface` 均在后台线程回调，直接更新 View 会崩溃（`CalledFromWrongThreadException`），状态更新须 post 到主线程。

## 相关代码入口（JSD-002）

- `app/src/main/java/io/github/joniexu/jsbridgedemo/window/BridgeWindow.kt` — `shouldOverrideUrlLoading` 四段顺序、`InterceptPolicy`、`launchExternal`（异步唤端 / `autoClosed` 关窗）、DEBUG 虚拟主机 `shouldInterceptRequest`。
- `app/src/main/java/io/github/joniexu/jsbridgedemo/window/WindowStack.kt` — 窗口栈 push / pop / 返回键；根窗口默认前缀。
- `app/src/main/java/io/github/joniexu/jsbridgedemo/bridge/AmapJsBridge.kt` — `pushWindow`（白名单校验 + 开窗即回调）/ `popWindow`（先回调再关窗）。
- `app/src/main/java/io/github/joniexu/jsbridgedemo/bridge/BridgeParams.kt` — `interceptUrls` / `headers` / `closeWhenLaunch` 解析（JVM 单测 `BridgeParamsTest`）。
- `app/src/main/assets/pay-transit.html` — 中转页模拟（唤微信 / 唤支付宝 / 普通跳转 / popWindow）。