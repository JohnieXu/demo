# Android 真机测试工具指南（adb / CDP / 截图定位）

> owner: JohnieXu ｜ updated: 2026-12-19 ｜ related: `BUILD.md`（路径与环境坑）、`ARCHITECTURE.md`、`tools/cdp-eval.ps1`、`requirements/JSD-002/JSD-002-冒烟执行报告.md`
> 用途：解释 JSD-002 真机（Redmi K30）测试中用到的关键工具、各自作用与原理，供后续真机 / 模拟器联调复用。

## 0. 全景：一次测试动作是怎么到达手机的

```
电脑（Windows）                                手机（Redmi K30）
──────────────────────────                    ─────────────────────────────────
PowerShell 脚本（"驾驶"逻辑）
  ├─ adb.exe ────── USB ─────────────────────▶ adbd 守护进程（手机上的 adb 服务端）
  │     shell am / pm / dumpsys / input ...      └─ 转发给系统服务（ActivityManager、PackageManager、InputManager…）
  │     screencap / logcat / install
  │
  └─ cdp-eval.ps1 ── HTTP/WebSocket ─▶ adb forward（端口转发）─▶ App 进程内 WebView 的 DevTools 服务
        （Chrome DevTools Protocol）         （unix socket: webview_devtools_remote_<pid>）
```

- **adb** 负责"手机级别"的操作：装包、启动 App、点屏幕、截图、读日志、查状态。
- **CDP（Chrome DevTools Protocol）** 负责"网页级别"的操作：直接在 WebView 里执行 JS、点页面按钮、读 DOM，不用碰屏幕。
- 两者配合：adb 把通道打通，CDP 在通道里操作页面，`dumpsys` / `screencap` / `logcat` 负责验证结果。

## 1. adb：Android 调试桥

**是什么**：Android SDK 自带的官方调试工具（`platform-tools/adb.exe`），是电脑和 Android 设备之间的统一通道。

**原理**：三个部分
- `adb` 客户端：每一条 `adb xxx` 命令。
- adb server：电脑后台常驻进程（监听 5037 端口），管理所有设备连接；多条命令共用它。
- adbd：手机上的守护进程，真正执行命令；通过 USB（或 Wi-Fi TCP/IP）和 server 通信。

**授权机制**：第一次连接时手机弹出「允许 USB 调试吗？」，电脑用一对 RSA 密钥（`~/.android/adbkey`）向手机证明身份，手机记下公钥后才把状态从 `unauthorized` 变成 `device`。错过弹窗会一直卡在 unauthorized；`adb kill-server` / `adb start-server` 可重新握手。

**`adb devices` 的三种状态**：`offline`（USB 识别了但没握手）/ `unauthorized`（等待手机授权）/ `device`（可用）。真机偶发掉回 offline（线材或 MIUI 省电），脚本里应加"检测状态 → `adb reconnect offline` → 重试"的保护。

### 1.1 用到的 adb 子命令

| 类别 | 命令 | 作用 | 原理 |
| --- | --- | --- | --- |
| 设备 | `adb devices -l` / `adb -s <序列号> …` | 列设备、指定真机（避免打到模拟器） | 多设备时必须 `-s` 选目标 |
| 安装 | `adb install -r app-debug.apk` | 把电脑上编译出的 APK 装到手机（`-r` 覆盖） | adb 推文件到手机临时目录，再调用系统 `pm install` |
| 启动 | `adb shell am start -W -n 包名/.HomeActivity` | 冷启动入口页；`-W` 等待启动完成并打印耗时 | `am` 是 ActivityManager 的命令行客户端（Binder 调系统服务）；adb shell 以 `shell` 用户（uid 2000）执行，可启动 `exported=false` 的 Activity |
| 停止 | `adb shell am force-stop 包名` | 彻底杀掉 App，保证冷启动 | 同上 |
| 前台判断 | `adb shell dumpsys activity activities` | 看 `mResumedActivity`（Android 12+ 为 `ResumedActivity:`）——判断微信 / 支付宝 / 拨号盘是否真的到了前台 | `dumpsys` 让系统服务 dump 自己的内部状态（只读） |
| 窗口焦点 | `adb shell dumpsys window` | 看 `mCurrentFocus` | 同上 |
| 设备信息 | `adb shell getprop ro.product.model` 等 | 型号、Android 版本、SDK；`wm size` / `wm density` 分辩率与密度 | 读系统属性；用于把截图坐标换算成真实触点坐标 |
| 包信息 | `adb shell dumpsys package 包名` | 看 `lastUpdateTime` 确认装上的是最新构建 | PackageManagerService 状态 |
| 已装应用 | `adb shell pm list packages` | 查微信 / 支付宝是否安装（决定"唤端成功"口径能否在真机验） | `pm` 是 PackageManager 的命令行客户端 |
| 模拟点击 | `adb shell input tap x y` | 点入口按钮、顶栏按钮 | 通过 InputManager 往系统输入队列注入触摸事件，与手指点击等价；坐标为屏幕物理像素 |
| 模拟按键 | `adb shell input keyevent KEYCODE_BACK` | 从微信 / 支付宝 / 拨号盘退回 App | 注入按键事件 |
| 截图 | `adb shell screencap -p /sdcard/s.png` + `adb pull` | 关键步骤截图留证 | `screencap` 让 SurfaceFlinger 把当前帧渲染成 PNG；`pull` 把文件拷回电脑 |
| 日志 | `adb logcat -d -s JSBridge:D AndroidRuntime:E` | 读桥调用日志；抓崩溃（如 `CalledFromWrongThreadException`） | 全局日志缓冲区，`-s` 按 Tag 过滤，`-d` 读完即退出 |
| 进程 | `adb shell pidof 包名` | 拿 App 进程号——**CDP 转发的 socket 名里要带 pid** | /proc 扫描 |
| 端口转发 | `adb forward tcp:9223 localabstract:webview_devtools_remote_<pid>` | 把电脑 9223 端口映射到 App 里 WebView 的调试 socket | adb 在电脑与手机间建隧道：发到 9223 的字节原样转给手机上的 Unix 抽象 socket |

> `adb shell xxx` 是"在手机上开一个 shell 执行 xxx"，所以 `dumpsys`、`am`、`pm`、`input`、`screencap` 都是**手机上的系统命令**。

## 2. WebView 远程调试 + Chrome DevTools Protocol（CDP）

"不碰屏幕就能操作网页"的核心。

**前提**：App 代码里调用 `WebView.setWebContentsDebuggingEnabled(true)`（本工程在 `MainActivity` 已开启）。打开后，WebView 进程会启动 DevTools 服务，监听 Unix 抽象 socket `webview_devtools_remote_<进程pid>`；手机上 `cat /proc/net/unix` 可见——所以必须先 `pidof`。

**链路**：
1. `adb forward tcp:9223 localabstract:webview_devtools_remote_<pid>`：把 socket 暴露到电脑 `127.0.0.1:9223`。
2. `GET http://127.0.0.1:9223/json`：返回目标列表，每个 WebView 窗口一个目标，带 `url` 与 `webSocketDebuggerUrl`；多窗口（支付中转页）时按 URL 选目标（`cdp-eval.ps1 -UrlMatch`）。
3. 通过 `webSocketDebuggerUrl` 建 WebSocket，发 `Runtime.evaluate`（`awaitPromise: true` 等 async 跑完，`returnByValue: true` 按 JSON 返回）——**JS 在 WebView 页面里执行**。

**本次用途**：
- 自测页：`document.getElementById('btnRunAll').click()` 触发"一键跑全部自动用例"，读 `summary` / `log` 得到"12/12 通过"。
- 中转页：`btnWeixin.click()`、`btnPop.click()` 模拟"唤起微信""popWindow 关闭本窗"。
- 原生通道直测：`window.__amapNative.getAppName(id, '{}')` 绕过 JS 门面直接调 `@JavascriptInterface`，验证契约断言。
- C 端登录页：读 `input[name=loginCode]` / `input[name=password]` / "登录"按钮结构，确认无验证码后用 JS 填表并点登录（Vue + Vant 受控输入需手动派发 `input` 事件）。

**封装**：`tools/cdp-eval.ps1`（.NET `ClientWebSocket`；参数 `-Expression` / `-Port` / `-UrlMatch`）。WebView 基于 Chromium，与 Chrome F12 的 DevTools 是同一套协议。

## 3. 截图 + 坐标：为什么真机改成"看图点屏幕"

模拟器上主要靠 **uiautomator**（`adb shell uiautomator dump` 导出界面无障碍树 XML，按文本取 `bounds` 定位）。Redmi K30（MIUI）上它一直返回 `null root node returned by UiTestAutomationBridge`（导出的是桌面旧文件），原因未继续根因（通常与"USB 调试（安全设置）"或窗口可访问性有关）。

替代：
- `input tap` 注入在 MIUI 上可用，改用它点击；
- 坐标从截图反推：截图 1080×2400，查看工具缩放到 922×2048，真实坐标 = 图上坐标 × (1080/922)。入口页"① 能力自测"中心 ≈ (540, 385)；模拟器坐标 (540, 287) 在真机会点空（状态栏高度 / 字体缩放不同）；
- 原生 TextView（状态栏窗口栈 / 唤端结果）无法用 CDP 读，用截图人工核对。

## 4. 一个完整闭环：「唤起微信 → 自动关窗」

| 步骤 | 工具 | 验证什么 |
| --- | --- | --- |
| ① 打开中转页 | CDP：自测页 `btnRunAll.click()`（用例 12 `pushWindow` 开窗） | 回调 `code:0`；`/json` 出现第二个目标 |
| ② 点"唤起微信" | CDP：中转页 `btnWeixin.click()` → `location.href='weixin://…'` | 原生 `shouldOverrideUrlLoading` 命中前缀 → 取消加载 → 异步 `startActivity` |
| ③ 微信到前台了吗 | `dumpsys activity activities` 看 `mResumedActivity` 是否 `com.tencent.mm/...` | 唤端成功（真机已装微信；模拟器只能走"未安装"口径） |
| ④ 证据 | `screencap` + `pull`，查看图片 | 状态栏："唤端拦截 → 唤端成功 → 窗口栈 1（已关闭 1 个窗口）" |
| ⑤ 退回 App | `input keyevent BACK` 循环直到 `mResumedActivity` 回到本应用 | 继续下一用例 |
| ⑥ 崩溃监控 | `logcat -d -s AndroidRuntime:E` | 无 FATAL |

## 5. 模拟器（无真机时）

- `emulator.exe -avd Medium_Phone_API_36.1 -WindowStyle Hidden`：电脑上跑 Android 虚拟机；`-no-window` 无头模式下 `screencap` 全黑（见 `BUILD.md`）。
- `adb emu kill`：只对模拟器有效。

## 6. 注意事项

- **授权与安全**：USB 调试授权 = 允许这台电脑控制手机；`adb shell` 权限很高（装包、注入点击、读日志），勿在不信任的电脑上点"允许"。
- **凭据**：测试账号运行时从 h5 仓 `联调入口.md` 读取再喂给页面，不写入本仓库任何文件。
- **盲点有风险**：坐标点击前必须确认目标在前台（`mResumedActivity` 守卫），否则可能点到桌面图标。
- **设备抖动**：offline 抖动靠"查状态 → reconnect → 重试"兜底；`uiautomator` 在该 MIUI 上不可用为已知限制。
- **多窗口**：`popWindow` 关闭目标窗口后 CDP 连接会被远端断开（`CloseAsync` 报未完成握手可忽略）。

## 7. 延伸关键词

`Android Debug Bridge (adb)` 架构；`adb shell` 下的 `am` / `pm` / `dumpsys` / `input` / `screencap`；`WebView.setWebContentsDebuggingEnabled` 远程调试；`Chrome DevTools Protocol` 的 `Runtime.evaluate`；`uiautomator` / `UiAutomation` 无障碍树；Android `logcat` 日志缓冲区。