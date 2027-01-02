# jsbridge-ios-demo Agent 规则

> updated: 2027-01-02

## 项目形态

- iOS 原生 UIKit + `WKWebView` demo，用 `WKScriptMessageHandler` 实现 JSBridge。
- 与 `jsbridge-android-demo` 对齐固定 14 个方法；新增方法必须同时更新 `Sources/Bridge/BridgeCore.swift`、`docs/ARCHITECTURE.md` 和本文件。
- 页面版式对齐 Android demo（入口选择页 / 容器 + 「调试」FAB + 调试面板 / 窗口栈与导航栏规则 / 内置自测页），控件保持 iOS 原生（UINavigationBar、UISwitch、sheet、SF Symbol）；对应关系见 `docs/ARCHITECTURE.md`「页面结构」。
- 内置页面（`Resources/*.html`）与 Android `assets/` 同源，修改用例时两侧同步。
- 使用 XcodeGen 管理 Xcode 工程，源代码只维护 `project.yml`，不提交生成的 `.xcodeproj`。
- 本地或 CI 构建前先执行：
  ```bash
  cd jsbridge-ios-demo
  xcodegen generate
  ```

## 质量门与产物

- CI workflow 是 `.github/workflows/jsbridge-ios-demo.yml`。
- 硬质量门是 iOS Simulator 单元测试加 Release 构建归档。
- 产物是 `jsbridge-ios-demo-unsigned-ipa`，实际文件为 `build/jsbridge-ios-demo-unsigned.ipa`。
- 未签名 IPA 只上传 GitHub Actions Artifacts，不提交 Git。
- 未签名 IPA 不能直接安装，也不能作为蒲公英 OTA 包；真机安装使用 Sideloadly / AltStore / SideStore 用免费 Apple ID 重签。
- 推送 `jsbridge-ios-demo/v*` tag 时使用 `.github/workflows/jsbridge-ios-demo-release.yml` 创建 GitHub Release，并上传 `jsbridge-ios-demo-<version>-unsigned.ipa`；Release 仍是未签名 demo 包，需本地重签安装。

## 关键约束

- 不提交 Apple 证书、私钥、profile、UDID 或任何 Apple ID 凭据。
- 不把未签名 IPA 误当作可直接分发的安装包。
- 不在 workflow 中使用付费开发者账号或签名 secrets。
- 修改桥契约时保持回调必达且只达一次，错误统一 `errorMessage`。
- 本子项目是 demo：定位默认 mock 档；system 档走 `CLLocationManager` + WGS84→GCJ-02（需在调试面板授予权限），高德档未接入；不做生产定位能力接入。
