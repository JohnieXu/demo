> updated: 2027-01-01  
> 状态：当前接入 `jsbridge-android-demo` 与 `jsbridge-ios-demo` 的日常 Artifacts 与 tag 触发 Release；后续按子项目扩展。

## 设计结论

本仓库是多个独立 demo 的集合，根目录没有统一构建入口，各子项目技术栈差异较大。因此产物构建采用 **“子项目自治 + 每个项目一个 GitHub Actions workflow”** 的机制：

- 每个子项目只描述自己的工具链、构建命令和产物路径。
- 日常构建使用 `actions/upload-artifact` 保存产物，不把 APK、二进制包等产物提交进 Git。
- 需要长期留存的版本使用 GitHub Releases；Release 仍基于同一个质量门和 debug APK。
- 现阶段不引入签名凭据、自动发版、第三方托管（如蒲公英）或根目录统一打包配置。
- 后续接入 Go / iOS 时，新增对应子项目的 workflow 和文档条目，不修改本机制的基础结构。

## 当前构建矩阵

| 子项目 | 产物 | workflow | 触发方式 |
| --- | --- | --- | --- |
| `jsbridge-android-demo` | debug APK | [.github/workflows/jsbridge-android-demo.yml](../../.github/workflows/jsbridge-android-demo.yml) | 推送到 `next` 且命中子项目或 workflow 变化；或手动 `workflow_dispatch` |
| `jsbridge-ios-demo` | unsigned IPA | [.github/workflows/jsbridge-ios-demo.yml](../../.github/workflows/jsbridge-ios-demo.yml) | 推送到 `next` 且命中子项目或 workflow 变化；或手动 `workflow_dispatch` |

## 当前 Release 矩阵

| 子项目 | Release 产物 | workflow | tag 示例 |
| --- | --- | --- | --- |
| `jsbridge-android-demo` | `jsbridge-android-demo-<version>-debug.apk` | [.github/workflows/jsbridge-android-demo-release.yml](../../.github/workflows/jsbridge-android-demo-release.yml) | `jsbridge-android-demo/v1.0.0` |
| `jsbridge-ios-demo` | `jsbridge-ios-demo-<version>-unsigned.ipa` | [.github/workflows/jsbridge-ios-demo-release.yml](../../.github/workflows/jsbridge-ios-demo-release.yml) | `jsbridge-ios-demo/v1.0.0` |

## jsbridge-android-demo 构建流程

1. 在 GitHub Actions 中触发 `Artifacts - jsbridge-android-demo`。
2. Actions 使用 `ubuntu-latest`，安装 Temurin JDK 17 和 Gradle 缓存。
3. 执行 Gradle 硬质量门：
   ```bash
   ./gradlew :app:assembleDebug :app:testDebugUnitTest
   ```
4. 编译和单元测试都通过后，上传 `jsbridge-android-demo/app/build/outputs/apk/debug/*.apk`。
5. 产物名称为 `jsbridge-android-demo-debug-apk`，在 workflow run 的 `Artifacts` 区域下载。

当前 `release` 构建没有签名配置，接入的 CI 产物是 debug APK，用于本地安装、联调和冒烟，不作为正式发布包。

## jsbridge-android-demo Release 流程

1. 日常 Artifacts 构建通过后，在已验证的 commit 上创建 tag。
2. 推送 tag：
   ```bash
   git tag jsbridge-android-demo/v1.0.0
   git push origin jsbridge-android-demo/v1.0.0
   ```
3. Release workflow 会执行同一套 Gradle 硬质量门。
4. 构建成功后，将 APK 重命名为 `jsbridge-android-demo-<version>-debug.apk`。
5. 使用 GitHub CLI 创建 Release，自动生成 Release notes，并上传 APK。
6. 在仓库的 Releases 页下载该 tag 对应的 APK。

Release 不使用自动发版：只有推送符合 `jsbridge-android-demo/v*` 的 tag 时才会创建。

## jsbridge-ios-demo 构建流程

1. 在 GitHub Actions 中触发 `Artifacts - jsbridge-ios-demo`。
2. Actions 使用 `macos-latest`，确认或安装 `xcodegen`，从 `project.yml` 生成 `jsbridge-ios-demo.xcodeproj`。
3. 在 iOS Simulator 上运行单元测试（关闭签名）：
   ```bash
   xcodebuild test -project jsbridge-ios-demo.xcodeproj -scheme JsBridgeIOSDemo \
     -destination "platform=iOS Simulator,name=<iPhone>" \
     CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM=""
   ```
4. 单元测试通过后，使用同一关闭签名参数执行 `Release` 归档：
   ```bash
   xcodebuild archive -project jsbridge-ios-demo.xcodeproj -scheme JsBridgeIOSDemo \
     -configuration Release -destination "generic/platform=iOS" \
     -archivePath build/JsBridgeIOSDemo.xcarchive \
     CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM=""
   ```
5. 从 `build/JsBridgeIOSDemo.xcarchive/Products/Applications/*.app` 打包生成 `build/jsbridge-ios-demo-unsigned.ipa`。
6. 上传 artifact `jsbridge-ios-demo-unsigned-ipa`，在 workflow run 的 `Artifacts` 区域下载。

### iOS 产物安装说明（无付费账号）

- CI 产物为**未签名 IPA**，不能直接在 iPhone 上安装，也不能作为蒲公英的 OTA 安装包。
- 推荐安装链路：下载 artifact 到 Windows → 使用 Sideloadly / AltStore / SideStore 用免费 Apple ID 重签安装到 iPhone。
- 免费 Apple ID 限制：单次签名有效期 7 天、最多约 3 个侧载 App，过期后需要重新签名安装。
- 后续如需 TestFlight 或稳定 Ad Hoc 分发，需单独评估付费 Apple Developer Program。

## jsbridge-ios-demo Release 流程

1. 日常 Artifacts 构建通过后，在已验证的 commit 上创建 tag：
   ```bash
   git tag jsbridge-ios-demo/v1.0.0
   git push origin jsbridge-ios-demo/v1.0.0
   ```
2. `Release - jsbridge-ios-demo` 执行与日常 Artifacts 相同的单测与未签名归档质量门。
3. 将未签名 IPA 重命名为 `jsbridge-ios-demo-<version>-unsigned.ipa`。
4. 使用 GitHub CLI 创建 Release 并上传该未签名 IPA，不在 Release workflow 中重复上传 Actions Artifact。
5. 在仓库 Releases 页下载后，仍需通过 Sideloadly / AltStore / SideStore 重签安装到 iPhone。

## 本地预检

推送或手动构建前，先在子项目目录执行同一命令：

```bash
cd jsbridge-android-demo
./gradlew :app:assembleDebug :app:testDebugUnitTest
```

Windows 环境使用：

```powershell
cd jsbridge-android-demo
.\gradlew.bat :app:assembleDebug :app:testDebugUnitTest
```

iOS 子项目本地预检需要 macOS + Xcode + XcodeGen：

```bash
cd jsbridge-ios-demo
xcodegen generate
```

## 后续扩展规则

接入新的 Go / iOS 或其他子项目时，遵循以下约定：

1. 新建 `.github/workflows/<子项目目录名>.yml`，不把它们合并进一个共享 matrix workflow。
2. workflow 名称使用 `Artifacts - <子项目目录名>`。
3. 只监听该子项目目录和自身 workflow 文件的路径变化。
4. 在对应子项目目录内执行构建命令，产物路径保持子项目内部结构。
5. 使用 `<子项目目录名>-<产物类型>` 作为 artifact 名称，例如 `jsbridge-android-demo-debug-apk`。
6. 上传前必须已有明确的构建成功信号；对 Android 使用 `if-no-files-found: error`，对其他平台选择等效的失败即终止方式。
7. 在本文“当前构建矩阵”中补充产物、workflow 和触发方式，并在对应子项目的 `AGENTS.md` 中说明构建入口。

8. 若需要长期留存版本，新建 `.github/workflows/<子项目目录名>-release.yml`，tag 模式使用 `<子项目目录名>/v*`。
9. Release 名称和产物文件名带上 `<子项目目录名>-<version>`，避免多工程 tag 与文件名冲突。
10. 在本文“当前 Release 矩阵”中补充 Release 产物、workflow 和 tag 示例。

## AI 构建指引

- 修改某个子项目前，先读取该子项目自身的 `AGENTS.md` 和构建配置。
- 不要在根目录臆造统一 `build` 命令。
- 新增产物构建时，先确认构建命令、产物类型和产物路径；工具链或签名凭据需要用户裁决时，不要直接入库。
- 日常构建只使用 GitHub Actions Artifacts；长期留存版本使用 GitHub Releases。
- 不要在 Release workflow 中重复上传 Actions Artifact；Release 本身就是持久产物。
- Release 必须由显式 tag 触发，不要在推送 `next` 分支时自动创建 Release。
