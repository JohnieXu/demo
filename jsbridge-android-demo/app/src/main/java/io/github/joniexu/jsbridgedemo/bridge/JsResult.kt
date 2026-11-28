package io.github.joniexu.jsbridgedemo.bridge

import org.json.JSONObject

/**
 * 回调结果封装。
 *
 * 契约：异步结果一律通过 callback(resultObj) 回传，**回调必达**（成功/失败/取消都要回调，禁止静默）。
 * 载荷形态按契约 §4：
 * - 定位：{ error: null | "1", longitude, latitude }
 * - 拨号/复制/标题/关闭：{ code, errorMsg }（code = 0 成功）
 * - 设备信息：{ deviceId, appVersion, systemVersion, model }
 */
object JsResult {

    /** 成功（code 形态）。 */
    fun ok(vararg extras: Pair<String, Any?>): String {
        val json = JSONObject()
        json.put("code", 0)
        json.put("errorMsg", JSONObject.NULL)
        extras.forEach { (k, v) -> json.put(k, v ?: JSONObject.NULL) }
        return json.toString()
    }

    /** 失败（code 形态）：code = -1 未实现/原生异常，-2 超时，-3 参数错误，其余为业务错误码。 */
    fun fail(code: Int, errorMsg: String, vararg extras: Pair<String, Any?>): String {
        val json = JSONObject()
        json.put("code", code)
        json.put("errorMsg", errorMsg)
        extras.forEach { (k, v) -> json.put(k, v ?: JSONObject.NULL) }
        return json.toString()
    }

    /** 定位成功：error = null，经纬度为 GCJ-02 浮点度数。 */
    fun locationSuccess(longitude: Double, latitude: Double): String {
        val json = JSONObject()
        json.put("error", JSONObject.NULL)
        json.put("longitude", longitude)
        json.put("latitude", latitude)
        return json.toString()
    }

    /** 定位失败：error = "1"（契约固定值）。 */
    fun locationFailure(message: String): String {
        val json = JSONObject()
        json.put("error", "1")
        json.put("errorMsg", message)
        json.put("longitude", JSONObject.NULL)
        json.put("latitude", JSONObject.NULL)
        return json.toString()
    }

    /** 设备信息。deviceId 用 ANDROID_ID 占位（契约允许拿不到时传空串）。 */
    fun systemInfo(deviceId: String, appVersion: String, systemVersion: String, model: String): String {
        val json = JSONObject()
        json.put("deviceId", deviceId)
        json.put("appVersion", appVersion)
        json.put("systemVersion", systemVersion)
        json.put("model", model)
        return json.toString()
    }
}