package io.github.joniexu.jsbridgedemo.bridge

import org.json.JSONObject

/**
 * 回调结果封装（统一键名 errorMessage，v1/v2 §4.5 / §4.9）。
 *
 * 契约：异步结果一律通过 callback(resultObj) 回传，**回调必达**（成功/失败/取消都要回调，禁止静默）。
 * code 语义：0 成功 / -1 通用失败（含超时、未实现、白名单拒绝）/ -2 用户取消或拒绝授权 / -3 参数错误。
 */
object JsResult {

    const val CODE_SUCCESS = 0
    const val CODE_FAIL = -1
    const val CODE_CANCEL = -2
    const val CODE_PARAM = -3

    /** 全桥统一坐标系标识（GCJ-02）。 */
    const val COORD_TYPE_GCJ02 = "gcj02"

    /** 成功（code 形态）：{ code: 0, errorMessage: null, ...extras }。 */
    fun ok(vararg extras: Pair<String, Any?>): String = base(CODE_SUCCESS, null, extras)

    /** 失败（code 形态）：{ code, errorMessage, ...extras }。 */
    fun fail(code: Int, errorMessage: String, vararg extras: Pair<String, Any?>): String =
        base(code, errorMessage, extras)

    /** 未实现 / 未知方法（契约 §4.5-4）：不得静默。 */
    fun notImplemented(): String = fail(CODE_FAIL, "method not implemented")

    private fun base(code: Int, errorMessage: String?, extras: Array<out Pair<String, Any?>>): String {
        val json = JSONObject()
        json.put("code", code)
        json.put("errorMessage", errorMessage ?: JSONObject.NULL)
        extras.forEach { (k, v) -> json.put(k, v ?: JSONObject.NULL) }
        return json.toString()
    }

    /**
     * 定位成功（v2 §4.2）：高德字段 error=null + 经纬度（GCJ-02 浮点度数）；
     * 我方必需字段 city（本次固定空串，JSD-002 D4）、coordType；统一字段 code / errorMessage。
     */
    fun locationSuccess(longitude: Double, latitude: Double): String {
        val json = JSONObject()
        json.put("error", JSONObject.NULL)
        json.put("longitude", longitude)
        json.put("latitude", latitude)
        json.put("city", "")
        json.put("coordType", COORD_TYPE_GCJ02)
        json.put("code", CODE_SUCCESS)
        json.put("errorMessage", JSONObject.NULL)
        return json.toString()
    }

    /** 定位失败（契约固定 error="1"）；code：拒绝授权 -2 / 其余 -1。 */
    fun locationFailure(code: Int, errorMessage: String): String {
        val json = JSONObject()
        json.put("error", "1")
        json.put("longitude", JSONObject.NULL)
        json.put("latitude", JSONObject.NULL)
        json.put("city", "")
        json.put("coordType", COORD_TYPE_GCJ02)
        json.put("code", code)
        json.put("errorMessage", errorMessage)
        return json.toString()
    }

    /** 设备信息（v1 §4.7 + 统一 code / errorMessage）。deviceId 用 ANDROID_ID 占位（契约允许拿不到时传空串）。 */
    fun systemInfo(deviceId: String, appVersion: String, systemVersion: String, model: String): String {
        return ok(
            "deviceId" to deviceId,
            "appVersion" to appVersion,
            "systemVersion" to systemVersion,
            "model" to model
        )
    }

    /** 宿主 APP 名称（v1 §4.8）：{ code: 0, errorMessage: null, data: { appName } }。 */
    fun appName(appName: String = "fjdx"): String {
        val data = JSONObject()
        data.put("appName", appName)
        return ok("data" to data)
    }

    /** 高德联合登录数据（v1 §4.10.6，demo 级固定值，仅验证契约形状）。 */
    fun authData(authData: String = "demo-auth-data"): String = ok("authData" to authData)

    /**
     * 状态栏 / 底部安全区高度（v3 §4.5，JSD-005）：`statusBarHeight` / `bottomSafeAreaHeight`
     * 为 CSS 像素（dp）数值，非沉浸形态恒为 0；取 0 或正数，不得为负；code / errorMessage 按通用约定。
     */
    fun systemBarHeight(statusBarHeight: Double, bottomSafeAreaHeight: Double): String = ok(
        "statusBarHeight" to statusBarHeight,
        "bottomSafeAreaHeight" to bottomSafeAreaHeight
    )
}
