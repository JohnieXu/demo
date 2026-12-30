package io.github.joniexu.jsbridgedemo.bridge

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.WindowInsets
import android.view.inputmethod.InputMethodManager
import android.webkit.JavascriptInterface
import io.github.joniexu.jsbridgedemo.BuildConfig
import io.github.joniexu.jsbridgedemo.location.LocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationResult
import io.github.joniexu.jsbridgedemo.window.BridgeWindow

/**
 * 原生通道：每个 WebView 窗口独立一个实例，注册为 window.__amapNative。
 *
 * 契约要点（开发方案 §3.5）：
 * - 12 个 @JavascriptInterface 方法，与 loader.js 一一对应（未实现方法不得注册）；
 * - 每个方法签名统一为 (callbackId, paramsJson)，结果通过 window.__jsbCallbacks[id](resultJson) 回传**发起窗口**；
 * - **回调必达**：成功/失败/取消/异常都要回调，禁止静默；
 * - @JavascriptInterface 方法运行在 JavaBridge 线程，所有 UI / WebView 操作切主线程。
 */
class AmapJsBridge(
    private val activity: Activity,
    private val window: BridgeWindow,
    private val locationProviderProvider: () -> LocationProvider,
    private val onStatus: (String) -> Unit,
    private val deliver: (callbackId: String, resultJson: String) -> Unit
) {

    private val mainHandler = Handler(Looper.getMainLooper())

    // ---------------------------------------------------------------- v2 四项

    /** 拨号（v2 §4.1）：调起系统拨号盘并填号（填号不直拨）；兼容 { number } 与裸字符串。 */
    @JavascriptInterface
    fun makePhoneCall(callbackId: String, paramsJson: String) {
        // 日志脱敏：号码属个人信息，只记录是否携带号码（全局规范 §6）
        Log.d(TAG, "makePhoneCall {number: <present>}")
        val number = BridgeParams.number(paramsJson)
        if (number.isBlank()) {
            deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_PARAM, "缺少号码（number）"))
            return
        }
        mainHandler.post {
            try {
                activity.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number")))
                deliverOnMain(callbackId, JsResult.ok("number" to number))
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "拨号失败：${e.message}"))
            }
        }
    }

    /** 定位（v2 §4.2）：实时定位，GCJ-02 浮点度数；成功 error=null，失败 error="1"；拒绝授权 code=-2。 */
    @JavascriptInterface
    fun getCurrentLocation(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getCurrentLocation $paramsJson")
        try {
            val provider = locationProviderProvider()
            provider.requestLocation { result ->
                val json = when (result) {
                    is LocationResult.Success -> JsResult.locationSuccess(result.longitude, result.latitude)
                    is LocationResult.Failure -> JsResult.locationFailure(
                        if (result.code == "PERMISSION_DENIED") JsResult.CODE_CANCEL else JsResult.CODE_FAIL,
                        "${result.code}: ${result.message}"
                    )
                }
                deliverOnMain(callbackId, json)
            }
        } catch (e: Throwable) {
            // 边界兜底：provider 抛异常时仍按失败回调（回调必达），不让异常击穿 JavaBridge 线程（CodeReview F-3）
            Log.e(TAG, "getCurrentLocation provider failed", e)
            deliverOnMain(callbackId, JsResult.locationFailure(JsResult.CODE_FAIL, "LOCATION_PROVIDER_ERROR: ${e.message}"))
        }
    }

    /**
     * 打开新 WebView（v2 §4.3）：解析入参 → 白名单校验 → 新窗口入栈；**开窗即回调** code=0。
     * 程序化 loadUrl 不经 shouldOverrideUrlLoading，故 url 必须在此单独过白名单（开发方案 D-02）。
     */
    @JavascriptInterface
    fun pushWindow(callbackId: String, paramsJson: String) {
        // 日志脱敏：支付链接含签名参数，只记录是否携带 headers / interceptUrls
        Log.d(TAG, "pushWindow {headers: <${paramsJson.contains("headers")}>, interceptUrls: <${paramsJson.contains("interceptUrls")}>}")
        when (val parsed = BridgeParams.pushWindow(paramsJson)) {
            is BridgeParams.PushWindow.Invalid -> deliverOnMain(callbackId, JsResult.fail(parsed.code, parsed.errorMessage))
            is BridgeParams.PushWindow.Ok -> {
                if (!BridgeConfig.isAllowed(parsed.url, BuildConfig.DEBUG)) {
                    deliverOnMain(
                        callbackId,
                        JsResult.fail(JsResult.CODE_FAIL, "url not allowed by whitelist: ${hostOf(parsed.url)}")
                    )
                    return
                }
                mainHandler.post {
                    try {
                        window.stack.push(parsed)
                        deliverOnMain(callbackId, JsResult.ok())
                    } catch (e: Throwable) {
                        deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "开窗失败：${e.message}"))
                    }
                }
            }
        }
    }

    /** 关闭当前 WebView（v2 §4.4）：直接关闭发起调用的窗口，不用 goBack() 代替；根窗口 → 关闭容器。 */
    @JavascriptInterface
    fun popWindow(callbackId: String, paramsJson: String) {
        Log.d(TAG, "popWindow")
        // 先回调（契约无需回调，到达不作硬要求），再在下一轮关窗，给页面接收机会
        deliverOnMain(callbackId, JsResult.ok())
        mainHandler.post { window.stack.pop(window) }
    }

    // ---------------------------------------------------------------- v3 两项（JSD-005）

    /**
     * 获取状态栏 / 底部安全区高度（v3 §4.5）：CSS 像素（dp）数值；非沉浸形态恒回 0（契约适用条件）；
     * 兼容三参与两参调用形态（`call(method, {}, cb)` / `call(method, cb)`，loader 侧 normalize 归一）；
     * 建议同步返回——本实现取最近一次 insets 派发值换算，立即回调（3 秒契约窗口内）。
     */
    @JavascriptInterface
    fun getSystemBarHeight(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getSystemBarHeight")
        val bars = window.stack.systemBars
        deliverOnMain(
            callbackId,
            JsResult.systemBarHeight(bars.statusBarHeightDp(), bars.bottomSafeAreaHeightDp())
        )
    }

    /**
     * 设置状态栏样式（v3 §4.6）：`{ dark: boolean }`——true = 页面顶部深色背景 → 状态栏文字 / 图标浅色；
     * false = 浅色背景 → 深色图标。同一次页面访问内可能多次调用，以最后一次为准（直接覆盖式设置）。
     * 入参非法（缺 dark / 非 boolean）回 -3 参数错误；成功回 { code: 0 }。
     */
    @JavascriptInterface
    fun setSystemBarStyle(callbackId: String, paramsJson: String) {
        val dark = BridgeParams.systemBarStyle(paramsJson)
        if (dark == null) {
            deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_PARAM, "缺少或非法的 dark（需为 boolean）"))
            return
        }
        Log.d(TAG, "setSystemBarStyle {dark: $dark}")
        mainHandler.post {
            try {
                window.stack.systemBars.setStatusBarStyle(dark)
                onStatus(if (dark) "状态栏样式：深色背景 → 浅色图标" else "状态栏样式：浅色背景 → 深色图标")
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "设置状态栏样式失败：${e.message}"))
            }
        }
    }

    // ---------------------------------------------------------------- v1 八项扩展

    /** 复制文本到系统剪贴板（v1 §4.3）。 */
    @JavascriptInterface
    fun setClipboard(callbackId: String, paramsJson: String) {
        val text = BridgeParams.string(paramsJson, "text")
        // 日志脱敏：剪贴板文本属敏感输入，只记录长度不记录内容
        Log.d(TAG, "setClipboard {text: <${text.length} chars>}")
        if (text.isEmpty()) {
            deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_PARAM, "缺少文本（text）"))
            return
        }
        mainHandler.post {
            try {
                val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("jsbridge", text))
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "复制失败：${e.message}"))
            }
        }
    }

    /** 隐藏软键盘（v1 §4.4，扩展方法）：无需参数；传入 callback 时仍回调一次。 */
    @JavascriptInterface
    fun hideKeyboard(callbackId: String, paramsJson: String) {
        Log.d(TAG, "hideKeyboard")
        mainHandler.post {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    activity.window.decorView.windowInsetsController?.hide(WindowInsets.Type.ime())
                } else {
                    val imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
                    activity.currentFocus?.let { imm.hideSoftInputFromWindow(it.windowToken, 0) }
                }
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "收起键盘失败：${e.message}"))
            }
        }
    }

    /** 地图导航（v1 §4.5，扩展方法）：调起系统地图（或地图应用选择器）导航至目标点。 */
    @JavascriptInterface
    fun openMapNavigation(callbackId: String, paramsJson: String) {
        Log.d(TAG, "openMapNavigation $paramsJson")
        val nav = BridgeParams.mapNavigation(paramsJson)
        if (nav == null) {
            deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_PARAM, "缺少或非法的 latitude/longitude（需为数字）"))
            return
        }
        mainHandler.post {
            try {
                val label = nav.name?.let { "($it)" }.orEmpty()
                val query = Uri.encode("${nav.latitude},${nav.longitude}$label")
                activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("geo:${nav.latitude},${nav.longitude}?q=$query")))
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "无可用地图应用：${e.message}"))
            }
        }
    }

    /** 设备信息（v1 §4.7）：deviceId 用 ANDROID_ID 占位（契约允许拿不到时传空串；IMEI 不可获取）。 */
    @JavascriptInterface
    fun getSystemInfo(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getSystemInfo $paramsJson")
        deliverOnMain(
            callbackId,
            JsResult.systemInfo(
                deviceId = deviceId(),
                appVersion = appVersion(),
                systemVersion = Build.VERSION.RELEASE ?: "",
                model = Build.MODEL ?: ""
            )
        )
    }

    /** 宿主 APP 名称（v1 §4.8，扩展方法）：本期固定 fjdx。 */
    @JavascriptInterface
    fun getAppName(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getAppName")
        deliverOnMain(callbackId, JsResult.appName())
    }

    /** 设置宿主标题（v1 §4.10.1，高德契约能力）。 */
    @JavascriptInterface
    fun setTitle(callbackId: String, paramsJson: String) {
        Log.d(TAG, "setTitle $paramsJson")
        val title = BridgeParams.string(paramsJson, "title")
        mainHandler.post {
            try {
                // JSD-003：写当前窗口导航栏标题；无栏窗口仅记日志（不造栏）
                val applied = window.setNavBarTitle(title)
                onStatus(if (applied) "导航栏标题已设置：$title" else "无导航栏窗口，setTitle 仅记录：$title")
                deliverOnMain(callbackId, JsResult.ok("title" to title))
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "设置标题失败：${e.message}"))
            }
        }
    }

    /** 行中分享（v1 §4.10.4，扩展方法）：系统分享面板；icon 为图片链接，demo 仅记录不下载。 */
    @JavascriptInterface
    fun openShare(callbackId: String, paramsJson: String) {
        Log.d(TAG, "openShare")
        val share = BridgeParams.share(paramsJson)
        if (share == null) {
            deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_PARAM, "缺少 message 或 actionUrl"))
            return
        }
        mainHandler.post {
            try {
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, "${share.message}\n${share.actionUrl}")
                    share.title?.let { putExtra(Intent.EXTRA_SUBJECT, it) }
                }
                activity.startActivity(Intent.createChooser(send, share.title ?: "分享"))
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(JsResult.CODE_FAIL, "分享失败：${e.message}"))
            }
        }
    }

    /** 高德联合登录数据（v1 §4.10.6）：demo 级固定值，仅验证契约形状。 */
    @JavascriptInterface
    fun getAuthData(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getAuthData")
        deliverOnMain(callbackId, JsResult.authData())
    }

    // ---------------------------------------------------------------- 内部工具

    /** 回传结果：切主线程后交给所属窗口执行 evaluateJavascript。 */
    private fun deliverOnMain(callbackId: String, resultJson: String) {
        mainHandler.post { deliver(callbackId, resultJson) }
    }

    private fun hostOf(url: String): String = runCatching { Uri.parse(url).host ?: "" }.getOrDefault("")

    /** 设备标识占位：ANDROID_ID（契约允许拿不到时传空串；IMEI 不可获取）。 */
    private fun deviceId(): String {
        return try {
            Settings.Secure.getString(activity.contentResolver, Settings.Secure.ANDROID_ID) ?: ""
        } catch (e: Throwable) {
            ""
        }
    }

    /** 宿主 APP 版本号。 */
    private fun appVersion(): String {
        return try {
            val info = activity.packageManager.getPackageInfo(activity.packageName, 0)
            info.versionName ?: ""
        } catch (e: Throwable) {
            ""
        }
    }

    companion object {
        private const val TAG = "JSBridge"
    }
}
