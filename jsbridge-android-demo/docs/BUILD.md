# jsbridge-android-demo 构建与本机环境说明

> 面向：本仓库的开发者 / AI 会话 ｜ 更新时间：2026-11-28
> 目的：固化**本机构建环境的坑**，避免每次重新排查（2026-11-28 首次搭建时在此耗时约 20 分钟）。

## 一、硬性前置：GRADLE_USER_HOME 必须显式设置

**这是本项目在本机构建的唯一大坑。**

本机把 `GRADLE_USER_HOME` 配在**用户级环境变量**里，值为 `G:\gradle`：

```
G:\gradle\wrapper\dists\gradle-8.13-bin\<hash>\gradle-8.13\   # Gradle 发行版（已解压）
G:\gradle\caches\modules-2\                                      # AGP / Kotlin 等依赖缓存
```

但**从某些工具链（含 AI 会话的非交互式 shell）启动的进程不继承该用户级变量**，此时 Gradle wrapper 会退回到 `C:\Users\<user>\.gradle`，于是：

1. 重新从 `services.gradle.org` 下载 gradle-8.13-bin.zip（约 137MB）；该地址直连速度约 **30KB/s**，实测卡了 8 分钟仍未完成；
2. 换镜像也未必成功（腾讯云镜像 HEAD 返回 200 且 Content-Length 正确，但 wrapper 解压报 `zip END header not found`）；
3. 最终定位原因：发行版早已在 `G:\gradle` 缓存中，只是 wrapper 没找到它。

**正确做法（命令行构建）**：

```powershell
cd D:\Projects\johniexu-demo\jsbridge-android-demo
$env:GRADLE_USER_HOME = "G:\gradle"      # ← 缺这行就会重新下载 Gradle
.\gradlew.bat :app:assembleDebug
```

> Android Studio 内部构建不受影响（IDE 自己解析并使用该用户级变量）。
> CI / 脚本构建请显式传入 `GRADLE_USER_HOME`。
>
> **模拟器截图**：`-no-window` 无头模式下 `adb shell screencap` 为全黑（JSD-002 实测）；取证请用带窗口的方式启动（上例的隐藏 / 最小化窗口均可），不要加 `-no-window`。
> **DEBUG 虚拟主机**：自测页 / 中转页经 `https://demo.local/<asset>` 加载（原生 `shouldInterceptRequest` 映射到 assets，仅 DEBUG），因契约要求 `pushWindow.url` 为 http/https，`file:///android_asset/` 不能作为开窗目标。
>
> **真机（MIUI）驱动要点**（JSD-002 实测）：`uiautomator dump` 对本 app 返回 `null root node`（旧 ui.xml 残留会误导读成桌面），
> 用 `screencap` 截图 + CDP `getBoundingClientRect` / `elementFromPoint` 定位后 `input tap`，或 CDP `Input.dispatchMouseEvent`（可信手势，可绕过弹窗拦截）；
> 地址栏输入后软键盘常驻（WebView 视口缩至 ~226 CSS），`KEYCODE_ESCAPE` 不收起键盘**且会关闭 BottomSheetDialog 调试面板（JSD-003 实测）**，收键盘只用 `KEYCODE_BACK`（由 IME 消费收起且不触发容器返回）；
> **调试面板驱动（JSD-003）**：入口为右下 FAB（mini，初始中心约 (957, 2277)@1080×2400，可拖动贴边）；面板展开后「pushWindow 导航栏」Switch 约 (965, 1445)、「清空 / 复制日志」约 (164 / 405, 1447)、地址按钮行 y≈1128；位置随日志行数与键盘变化，**先截图再量坐标**。WebView 占满用 CDP `innerHeight × devicePixelRatio` 对比 `wm size`（减状态栏 insets）测量。
> 设备 `offline ↔ unauthorized` 抖动时 `adb kill-server && adb start-server` 后恢复。

**症状 → 原因对照**：

| 症状 | 原因 | 处置 |
| --- | --- | --- |
| 构建卡在 Downloading gradle-8.13-bin.zip 迟迟不动 | 未继承 GRADLE_USER_HOME | 设置 `$env:GRADLE_USER_HOME = "G:\gradle"` |
| Could not unzip ... zip END header not found | 镜像下载内容异常/被截断 | 换回官方地址并指向 G:\gradle 缓存（此时不再下载） |
| SDK location not found | local.properties 缺失或路径不对 | 写 `sdk.dir=D\:\\Programs\\Android\\SDK`（该文件已 gitignore） |

## 二、本机环境速查

| 项 | 值 | 说明 |
| --- | --- | --- |
| JDK | Temurin 17.0.17（C:\Program Files\Eclipse Adoptium\jdk-17.0.17.10-hotspot） | 在 PATH；AGP 8.13 要求 JDK 17+ |
| Android SDK | D:\Programs\Android\SDK | 写入 local.properties（勿入库） |
| adb | D:\Programs\Android\SDK\platform-tools\adb.exe | **不在 PATH**，需全路径调用或自行加 PATH |
| emulator | D:\Programs\Android\SDK\emulator\emulator.exe | 同上，不在 PATH |
| Gradle / AGP / Kotlin | 8.13 / 8.13.1 / 2.0.21 | 与 lynx-android-demo 对齐，复用本机缓存 |
| AVD | Medium_Phone_API_36.1、Small_Phone | 模拟器验证用 |
| 真机 | Redmi K30（phoenix，Android 12 / SDK 31，1080×2400 @440dpi） | USB 调试需在手机端授权 |
| 工程版本口径 | minSdk 24 / targetSdk 36 / compileSdk 36，JVM target 11 | 零三方依赖 |

## 三、常用命令

```powershell
# 编译（务必先设 GRADLE_USER_HOME）
$env:GRADLE_USER_HOME = "G:\gradle"
.\gradlew.bat :app:assembleDebug
.\gradlew.bat :app:installDebug

# 启动模拟器（最小化后台运行）
Start-Process "D:\Programs\Android\SDK\emulator\emulator.exe" -ArgumentList "-avd","Medium_Phone_API_36.1","-no-snapshot-save" -WindowStyle Minimized
# 注意（JSD-003 实测）：由一次性命令派生的 emulator.exe 会随该命令结束被回收——AI 会话中请在长驻会话里直接运行
#   emulator.exe（-no-snapshot-load 冷启约 30s），adb 操作另开会话；真机 + 模拟器同时在线时所有 adb 命令带 -s <serial>
# AI 会话脚本注意（JSD-004 实测）：PowerShell 里 [System.IO.File]::ReadAllText / WriteAllText 不跟随 Set-Location（相对路径按进程 CWD 解析，会误写到别的仓库）→ 一律用绝对路径或先设 [Environment]::CurrentDirectory；数组字面量里逗号优先级高于 +，拼接式替换改用 here-string 单对替换；$pid 是只读自动变量，取应用 pid 用别的变量名

# 设备安装与启动
adb devices -l
adb install -r app\build\outputs\apk\debug\app-debug.apk
adb shell am start -n io.github.joniexu.jsbridgedemo/.HomeActivity

# 取证
adb shell screencap -p /sdcard/s.png
adb pull /sdcard/s.png <本地路径>
adb logcat -d -s JSBridge:D        # 桥调用日志（Tag=JSBridge）
```

## 三点五、单元测试与真机页面驱动

```powershell
# 单元测试（坐标转换等纯逻辑，JVM 直跑，不需设备）
$env:GRADLE_USER_HOME = "G:\gradle"
.\gradlew.bat :app:testDebugUnitTest

# 真机 WebView 远程调试（精确驱动页面，避免盲点坐标）
adb -s 1d60e20a forward tcp:9222 localabstract:webview_devtools_remote_<appPid>
pwsh -NoProfile -File tools\cdp-eval.ps1 -Expression "document.getElementById('btnLocation').click(); 'clicked'"
```

> `tools/cdp-eval.ps1` 是会话期沉淀的调试助手（经 `adb forward` 的 CDP 通道在真机 WebView 里执行 JS 并回传结果）。
> 需先 `WebView.setWebContentsDebuggingEnabled(true)`（工程内已开启）。
> JSD-002 起支持 `-UrlMatch <子串>`：多窗口（窗口栈）场景下按 URL 选择目标 WebView，未命中回退到第一个 page。
> 目标列表偶发 `The response ended prematurely`（WebView devtools `/json` 单连接特性）时重试即可；目标窗口被 `popWindow` 关闭时 `CloseAsync` 报远端未完成握手可忽略。

## 四、真机连不上时的排查顺序

| 状态 | 含义 | 处置 |
| --- | --- | --- |
| offline | USB 已识别但 adb 未握手 | 手机解锁 + 确认「USB 调试已授权」；`adb reconnect offline`；换数据线/USB 口（**充电线不能传数据**） |
| unauthorized | 电脑 RSA 指纹未确认 | 手机弹窗点「允许」；或把 USB 模式切为「文件传输」 |
| device | 正常 | — |

实测：`adb reconnect offline` 后由 unauthorized → 授权弹窗确认 → device。

## 五、多设备注意事项

真机与模拟器同时在线时，**所有 adb 命令必须带 `-s <serial>`**，否则报 `more than one device/emulator`：

```powershell
adb -s 1d60e20a shell am start -n ...    # 真机 Redmi K30
adb -s emulator-5554 shell ...          # 模拟器
```
