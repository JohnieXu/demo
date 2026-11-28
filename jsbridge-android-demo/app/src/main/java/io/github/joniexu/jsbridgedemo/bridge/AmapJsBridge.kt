package io.github.joniexu.jsbridgedemo.bridge

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.webkit.JavascriptInterface
import io.github.joniexu.jsbridgedemo.location.LocationProvider
import io.github.joniexu.jsbridgedemo.location.LocationResult
import org.json.JSONObject

/**
 * 原生通道：addJavascriptInterface 注册为 window.__amapNative。
 *
 * 契约要点：
 * - 6 个 @JavascriptInterface 方法，与 loader.js 一一对应（未实现方法不得注册）；
 * - 每个方法签名统一为 (callbackId, paramsJson)，结果通过 window.__jsbCallbacks[id](resultJson) 回传；
 * - **回调必达**：成功/失败/取消/异常都要回调，禁止静默；
 * - @JavascriptInterface 方法运行在 JavaBridge 线程，所有 UI / WebView 操作切主线程。
 */
class AmapJsBridge(
    private val activity: Activity,
    private val locationProviderProvider: () -> LocationProvider,
    private val onTitleChanged: (String) -> Unit,
    private val deliver: (callbackId: String, resultJson: String) -> Unit
) {

    private val mainHandler = Handler(Looper.getMainLooper())

    /** 定位：实时定位，GCJ-02 浮点度数；失败时 error = "1"。 */
    @JavascriptInterface
    fun getCurrentLocation(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getCurrentLocation $paramsJson")
        val provider = locationProviderProvider()
        provider.requestLocation { result ->
            val json = when (result) {
                is LocationResult.Success -> JsResult.locationSuccess(result.longitude, result.latitude)
                is LocationResult.Failure -> JsResult.locationFailure("${result.code}: ${result.message}")
            }
            deliverOnMain(callbackId, json)
        }
    }

    /** 设备信息：deviceId / appVersion / systemVersion / model。 */
    @JavascriptInterface
    fun getSystemInfo(callbackId: String, paramsJson: String) {
        Log.d(TAG, "getSystemInfo $paramsJson")
        val json = JsResult.systemInfo(
            deviceId = deviceId(),
            appVersion = appVersion(),
            systemVersion = Build.VERSION.RELEASE ?: "",
            model = Build.MODEL ?: ""
        )
        deliverOnMain(callbackId, json)
    }

    /** 拨号：调起系统拨号盘并填号（填号不直拨），不直接发起通话。 */
    @JavascriptInterface
    fun makePhoneCall(callbackId: String, paramsJson: String) {
        // 日志脱敏：号码属个人信息，只记录是否携带号码
        Log.d(TAG, "makePhoneCall {number: <present>}")
        val number = extractNumber(paramsJson)
        if (number.isBlank()) {
            deliverOnMain(callbackId, JsResult.fail(-3, "缺少号码（number）"))
            return
        }
        mainHandler.post {
            try {
                val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number"))
                activity.startActivity(intent)
                deliverOnMain(callbackId, JsResult.ok("number" to number))
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(1, "拨号失败：${e.message}"))
            }
        }
    }

    /** 复制文本到系统剪贴板。 */
    @JavascriptInterface
    fun setClipboard(callbackId: String, paramsJson: String) {
        val text = extractString(paramsJson, "text")
        // 日志脱敏：剪贴板文本属敏感输入，只记录长度不记录内容（全局规范 §6）
        Log.d(TAG, "setClipboard {text: <${text.length} chars>}")
        if (text.isEmpty()) {
            deliverOnMain(callbackId, JsResult.fail(-3, "缺少文本（text）"))
            return
        }
        mainHandler.post {
            try {
                val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("jsbridge", text))
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(1, "复制失败：${e.message}"))
            }
        }
    }

    /** 设置宿主标题（高德契约能力）。 */
    @JavascriptInterface
    fun setTitle(callbackId: String, paramsJson: String) {
        Log.d(TAG, "setTitle $paramsJson")
        val title = extractString(paramsJson, "title")
        mainHandler.post {
            try {
                activity.title = title
                onTitleChanged(title)
                deliverOnMain(callbackId, JsResult.ok("title" to title))
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(1, "设置标题失败：${e.message}"))
            }
        }
    }

    /** 关闭当前 WebView 宿主（高德契约能力）。 */
    @JavascriptInterface
    fun popWindow(callbackId: String, paramsJson: String) {
        Log.d(TAG, "popWindow $paramsJson")
        mainHandler.post {
            try {
                activity.finish()
                deliverOnMain(callbackId, JsResult.ok())
            } catch (e: Throwable) {
                deliverOnMain(callbackId, JsResult.fail(1, "关闭失败：${e.message}"))
            }
        }
    }

    /** 回传结果：切主线程后交给宿主执行 evaluateJavascript。 */
    private fun deliverOnMain(callbackId: String, resultJson: String) {
        mainHandler.post { deliver(callbackId, resultJson) }
    }

    /** 取号码：兼容 { number } 与裸字符串两种形态。 */
    private fun extractNumber(paramsJson: String): String {
        val raw = paramsJson.trim()
        if (raw.isEmpty()) return ""
        if (raw.startsWith("\"")) {
            return try {
                JSONObject("{\"v\":$raw}").optString("v").trim()
            } catch (e: Throwable) {
                raw.trim('"')
            }
        }
        return try {
            JSONObject(raw).optString("number").trim()
        } catch (e: Throwable) {
            ""
        }
    }

    /** 取字符串字段。 */
    private fun extractString(paramsJson: String, key: String): String {
        return try {
            JSONObject(paramsJson).optString(key).trim()
        } catch (e: Throwable) {
            ""
        }
    }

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
