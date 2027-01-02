> updated: 2027-01-02
> 状态：iOS JSBridge demo 首个可构建、可真机侧载验证版本。

# jsbridge-ios-demo 架构

## 目标

用 iOS 原生 `WKWebView` 验证与 `jsbridge-android-demo` 相同的 JSBridge 调用链：

1. 页面侧调用 `window.loadJSBridge(main)` 挂载 `window.JSBridge`。
2. `loader.js` 通过 `window.__amapNative[method](callbackId, paramsJson)` 调用原生。
3. iOS 注入一个 `__amapNative` 兼容层，把调用转发到 `WKScriptMessageHandler`。
4. 原生处理后通过 `window.__jsbCallbacks[callbackId](resultJson)` 回调发起页面。
5. 回调必达且只达一次，统一 `code` / `errorMessage` 契约。

## 方法集

与 Android demo 保持一致，当前固定 14 个方法：

| 方法 | iOS demo 行为 |
| --- | --- |
| `makePhoneCall` | 打开 `tel://` |
| `getCurrentLocation` | 返回固定 Mock 坐标，避免首版引入定位权限 |
| `pushWindow` | push 新的 `WKWebView` 页面（允许 `https://` 和本地 `file://`） |
| `popWindow` | pop 当前页面 |
| `setClipboard` | 写入 `UIPasteboard` |
| `hideKeyboard` | 结束 WebView 编辑状态 |
| `openMapNavigation` | 打开 Apple Maps 导航 |
| `getSystemInfo` | 返回 demo 设备信息 |
| `getAppName` | 固定返回 `fjdx` |
| `setTitle` | 修改 UINavigationItem 标题 |
| `openShare` | 打开系统分享面板 |
| `getAuthData` | 返回 demo 固定值 |
| `getSystemBarHeight` | 返回 safe area 栏高 |
| `setSystemBarStyle` | 切换状态栏浅色/深色图标 |

未实现或未知方法不在 `JSBridgeKeys` 中，回调 `{ code: -1, errorMessage: "method not implemented" }`。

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
