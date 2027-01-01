> updated: 2027-01-01  
> 状态：当前仅接入 `jsbridge-android-demo`；后续按子项目扩展。

## 设计结论

本仓库是多个独立 demo 的集合，根目录没有统一构建入口，各子项目技术栈差异较大。因此产物构建采用 **“子项目自治 + 每个项目一个 GitHub Actions workflow”** 的机制：

- 每个子项目只描述自己的工具链、构建命令和产物路径。
- 使用 `actions/upload-artifact` 保存产物，不把 APK、二进制包等产物提交进 Git。
- 现阶段只接入 Android 的 debug APK；不引入签名、发布、托管或统一打包配置。
- 后续接入 Go / iOS 时，新增对应子项目的 workflow 和文档条目，不修改本机制的基础结构。

## 当前构建矩阵

| 子项目 | 产物 | workflow | 触发方式 |
| --- | --- | --- | --- |
| `jsbridge-android-demo` | debug APK | [.github/workflows/jsbridge-android-demo.yml](../../.github/workflows/jsbridge-android-demo.yml) | 推送到 `next` 且命中子项目或 workflow 变化；或手动 `workflow_dispatch` |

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

## 后续扩展规则

接入新的 Go / iOS 或其他子项目时，遵循以下约定：

1. 新建 `.github/workflows/<子项目目录名>.yml`，不把它们合并进一个共享 matrix workflow。
2. workflow 名称使用 `Artifacts - <子项目目录名>`。
3. 只监听该子项目目录和自身 workflow 文件的路径变化。
4. 在对应子项目目录内执行构建命令，产物路径保持子项目内部结构。
5. 使用 `<子项目目录名>-<产物类型>` 作为 artifact 名称，例如 `jsbridge-android-demo-debug-apk`。
6. 上传前必须已有明确的构建成功信号；对 Android 使用 `if-no-files-found: error`，对其他平台选择等效的失败即终止方式。
7. 在本文“当前构建矩阵”中补充产物、workflow 和触发方式，并在对应子项目的 `AGENTS.md` 中说明构建入口。

## AI 构建指引

- 修改某个子项目前，先读取该子项目自身的 `AGENTS.md` 和构建配置。
- 不要在根目录臆造统一 `build` 命令。
- 新增产物构建时，先确认构建命令、产物类型和产物路径；工具链或签名凭据需要用户裁决时，不要直接入库。
- 本机制只使用 GitHub Actions Artifacts；如需改成 Releases、内部制品库或签名发布，应另行评估并取得确认。
