> updated: 2027-01-02（页面对齐 Android：入口页 / 容器 / 调试面板 / 窗口栈）
> 状态：可构建、可真机侧载验证；页面版式与 `jsbridge-android-demo` 对齐，控件保持 iOS 原生。

# jsbridge-ios-demo 架构

## 目标

用 iOS 原生 `WKWebView` 验证与 `jsbridge-android-demo` 相同的 JSBridge 调用链，并复刻其页面：
入口选择页 → WebView 容器（可拖动「调试」FAB + 调试面板）→ 内置自测页 / 支付中转页 / 页面侧参考实现。

1. 页面侧调用 `window.loadJSBridge(main)` 挂载 `window.JSBridge`。
2. `loader.js` 通过 `window.__amapNative[method](callbackId, paramsJson)` 调用原生。
3. 每个窗口注入一个 `__amapNative` 兼容层（`WKUserScript`，atDocumentStart），把调用转发到该窗口的 `WKScriptMessageHandler`。
4. 原生处理后通过 `window.__jsbCallbacks[callbackId](resultJson)` 回调**发起窗口**。
5. 回调必达且只达一次，统一 `code` / `errorMessage` 契约（`errorMessage` 成功时为 `null`，与 Android 同形态）。

## 方法集

与 Android demo 保持一致，固定 14 个方法（v2 四项 + v1 八项 + v3 两项）：

| 方法 | iOS demo 行为 |
| --- | --- |
| `makePhoneCall` | 打开 `tel://`（iOS 由系统弹拨号确认，填号不直拨）；兼容 `{ number }` 与裸字符串 |
| `getCurrentLocation` | 按调试面板「定位档位」：mock 固定坐标 / `CLLocationManager` + WGS84→GCJ-02 / 高德档（未接入，按失败回调） |
| `pushWindow` | 校验入参与白名单后，在**窗口栈**内新开窗口（可选原生导航栏，按 `NavBarPolicy` 决策）；`headers` 仅首次加载附加 |
| `popWindow` | 关闭发起调用的窗口；根窗口 → 关闭容器回入口页 |
| `setClipboard` | 写入 `UIPasteboard` |
| `hideKeyboard` | 结束 WebView 编辑状态 |
| `openMapNavigation` | 打开 Apple Maps 驾车导航 |
| `getSystemInfo` | `identifierForVendor` / 版本 / 系统版本 / 机型 |
| `getAppName` | 固定返回 `{ data: { appName: "fjdx" } }` |
| `setTitle` | 写当前窗口导航栏标题；无栏窗口仅记日志（不造栏） |
| `openShare` | 系统分享面板（`message` 与 `actionUrl` 必传） |
| `getAuthData` | 返回 demo 固定值 |
| `getSystemBarHeight` | 容器形态 A（非沉浸，默认）恒回 0；形态 B（沉浸）回真实安全区高度（pt = CSS px） |
| `setSystemBarStyle` | 切换状态栏浅色 / 深色图标 |

未实现或未知方法不在 `JSBridgeKeys` 中，回调 `{ code: -1, errorMessage: "method not implemented" }`。

## 页面结构（对齐 Android，控件保持 iOS 原生）

| Android | iOS | 说明 |
| --- | --- | --- |
| `HomeActivity` + `activity_home.xml` | `HomeViewController` | 页眉 / 标题 / 副标题 / 主卡「JSBridge 能力自测」/ 次卡「电信 H5 联调」/ 可折叠「联调说明」/ 页脚；卡片用 `UIControl`，标签为胶囊 `PaddingLabel` |
| `MainActivity` + `activity_main.xml` | `ContainerViewController` | 窗口栈占满 + 可拖动贴边的胶囊「调试」FAB（SF Symbol `slider.horizontal.3` + 数字未读）；左边缘右滑 = Android 返回键语义 |
| `dialog_debug_panel.xml`（BottomSheetDialog） | `DebugPanelViewController`（`UISheetPresentationController`，large / medium） | 头部「返回入口」+ 地址 / 定位 / 窗口 / 日志四卡；`UISwitch`、菜单按钮（替代 Spinner）、`UITextField`、`UITextView` |
| `WindowStack` / `BridgeWindow` / `NavBarPolicy` | 同名 Swift 类型 | 单容器内多 `WKWebView`；有栏窗口用 `UINavigationBar`（chevron + 「返回」）；根窗口永不建栏，页面自绘导航 |
| `SystemBarController` | `SystemBars` | 形态 A：窗口容器约束到安全区；形态 B：约束到屏幕边缘，页面经 `env(safe-area-inset-*)` / 桥值自行避让 |
| `test.html` / `pay-transit.html` / `bridge-demo.html` | 同名内置页面 | 内容与 Android 相同；`https://demo.local/<asset>` 虚拟主机以 `loadHTMLString(baseURL:)` 载入（iOS 无请求拦截） |

色板 `Palette` 取 Material 3 Light 基线（primary `#6750A4` 等），demo 固定浅色主题（`UIWindow.overrideUserInterfaceStyle = .light`）。

## 目录职责

```
Sources/
  AppDelegate.swift            # 窗口根 = AppNavigationController(HomeViewController)；导航栏全隐藏，状态栏样式交顶层页
  HomeViewController.swift     # 入口选择页（LAUNCHER）
  ContainerViewController.swift# 容器：窗口栈宿主 + FAB + 面板 + 边缘返回 + 定位档位 / 形态切换 / 状态日志
  DebugPanelViewController.swift # 调试面板（sheet）
  Bridge/
    BridgeCore.swift           # BridgeMethod / BridgeConfig（白名单、虚拟主机、入口）/ BridgeParams / BridgeResult（纯逻辑，单测）
    JsBridge.swift             # 每窗口一个 WKScriptMessageHandler：14 个方法分发，回调回发起窗口
  Window/
    NavBarPolicy.swift         # pushWindow 导航栏五级规则（纯函数，单测）
    WindowStack.swift          # WindowStack（pushRoot / push / pop / onBackPressed / reset / dispose）+ SystemBars
    BridgeWindow.swift         # 窗口 = UINavigationBar(可选) + WKWebView；__amapNative 兼容层与 loader.js 注入；导航拦截；虚拟主机
  Location/LocationProvider.swift # LocationTier / 三档 provider / CoordinateConverter
  Support/StatusLog.swift      # StatusLog（环形 200 行 + 未读）+ UrlDisplay
  Ui/Components.swift          # Palette / PaddingLabel / 卡片·标签·按钮复用件
Resources/
  loader.js                    # 与 Android 完全一致的 JS 门面
  test.html / pay-transit.html / bridge-demo.html
Tests/                         # BridgeCore / NavBarPolicy / StatusLog+UrlDisplay / CoordinateConverter
```

## 导航拦截顺序（`BridgeWindow.decidePolicyFor`，仅主框架）

1. 命中 `interceptPrefixes`（默认 `alipay` / `weixin` / `sms` / `tel`）→ 取消加载 + `UIApplication.open` 唤端；`closeWhenLaunch=true` 且唤端成功 → 自动关窗一次；失败 → 提示并保留窗口。
2. `http(s)`：DEBUG 虚拟主机 `demo.local` → 内置页面；否则按白名单放行 / 拦截（只管主框架，不管 XHR）。
3. 内置 `file://` 页面放行；其余 scheme 拦截并记录。

`pushWindow.url` 在入栈前单独过白名单（程序化加载不经导航策略）。非白名单跳转只拦截主框架导航，页面留在原地址。

## 工程生成

本子项目不提交二进制 `xcodeproj`，使用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 从 `project.yml` 生成：

```bash
cd jsbridge-ios-demo
xcodegen generate
```

CI 与旧 Mac 本地构建都先生成工程，再执行 Xcode 构建命令。

## 构建与产物

当前只接入未签名 IPA：

1. CI 使用 GitHub macOS runner。
2. `xcodegen generate` 生成 `jsbridge-ios-demo.xcodeproj`。
3. 先跑 iOS Simulator 单元测试。
4. 再用 `CODE_SIGNING_ALLOWED=NO` 生成未签名 `.xcarchive`。
5. 从 archive 的 `Products/Applications/*.app` 打出 `Payload/*.app/*.ipa`。
6. 上传 artifact `jsbridge-ios-demo-unsigned-ipa`。

未签名 IPA 不能直接 OTA 安装，也不能直接上传蒲公英作为可安装包。真机验证使用 Windows 上的 Sideloadly / AltStore / SideStore，用免费 Apple ID 重新签名后安装。
