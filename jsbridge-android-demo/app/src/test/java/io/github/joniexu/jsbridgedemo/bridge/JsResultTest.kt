package io.github.joniexu.jsbridgedemo.bridge

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * JsResult 回调载荷单测（开发方案 §10 单测矩阵）。
 *
 * 口径：统一错误键 errorMessage（不得残留旧键 errorMsg）；定位成功 error=null、失败 error="1"；
 * city 本次固定空串（JSD-002 D4）；coordType 固定 gcj02。
 */
class JsResultTest {

    @Test
    fun `定位成功形态满足 v2 契约`() {
        val json = JSONObject(JsResult.locationSuccess(118.089425, 24.479833))
        assertTrue(json.isNull("error"))
        assertEquals(118.089425, json.getDouble("longitude"), 1e-9)
        assertEquals(24.479833, json.getDouble("latitude"), 1e-9)
        assertEquals("", json.getString("city"))
        assertEquals("gcj02", json.getString("coordType"))
        assertEquals(0, json.getInt("code"))
        assertTrue(json.isNull("errorMessage"))
        assertFalse(json.has("errorMsg"))
    }

    @Test
    fun `定位失败形态 error 为 1 且经纬度为空`() {
        val json = JSONObject(JsResult.locationFailure(JsResult.CODE_CANCEL, "PERMISSION_DENIED: 未授予定位权限"))
        assertEquals("1", json.getString("error"))
        assertTrue(json.isNull("longitude"))
        assertTrue(json.isNull("latitude"))
        assertEquals("", json.getString("city"))
        assertEquals("gcj02", json.getString("coordType"))
        assertEquals(-2, json.getInt("code"))
        assertEquals("PERMISSION_DENIED: 未授予定位权限", json.getString("errorMessage"))
        assertFalse(json.has("errorMsg"))
    }

    @Test
    fun `ok 与 fail 统一携带 code 与 errorMessage`() {
        val ok = JSONObject(JsResult.ok("title" to "t"))
        assertEquals(0, ok.getInt("code"))
        assertTrue(ok.isNull("errorMessage"))
        assertEquals("t", ok.getString("title"))
        val fail = JSONObject(JsResult.fail(JsResult.CODE_PARAM, "缺少号码（number）"))
        assertEquals(-3, fail.getInt("code"))
        assertEquals("缺少号码（number）", fail.getString("errorMessage"))
        assertFalse(fail.has("errorMsg"))
    }

    @Test
    fun `未实现方法回 method not implemented`() {
        val json = JSONObject(JsResult.notImplemented())
        assertEquals(-1, json.getInt("code"))
        assertEquals("method not implemented", json.getString("errorMessage"))
    }

    @Test
    fun `getAppName 与 getAuthData 形态`() {
        assertEquals("fjdx", JSONObject(JsResult.appName()).getJSONObject("data").getString("appName"))
        val auth = JSONObject(JsResult.authData())
        assertEquals("demo-auth-data", auth.getString("authData"))
        assertEquals(0, auth.getInt("code"))
    }

    @Test
    fun `systemInfo 四字段加统一 code`() {
        val json = JSONObject(JsResult.systemInfo("dev", "1.0", "16", "model-x"))
        assertEquals("dev", json.getString("deviceId"))
        assertEquals("1.0", json.getString("appVersion"))
        assertEquals("16", json.getString("systemVersion"))
        assertEquals("model-x", json.getString("model"))
        assertEquals(0, json.getInt("code"))
        assertTrue(json.isNull("errorMessage"))
    }

    @Test
    fun `extras 中的 null 值序列化为 JSON null`() {
        val json = JSONObject(JsResult.ok("title" to null))
        assertTrue(json.isNull("title"))
        assertEquals(JSONObject.NULL, json.opt("title"))
    }

    @Test
    fun `systemBarHeight 满足 v3 契约形态`() {
        val json = JSONObject(JsResult.systemBarHeight(24.0, 15.27))
        assertEquals(0, json.getInt("code"))
        assertTrue(json.isNull("errorMessage"))
        assertEquals(24.0, json.getDouble("statusBarHeight"), 1e-9)
        assertEquals(15.27, json.getDouble("bottomSafeAreaHeight"), 1e-9)
        assertFalse(json.has("errorMsg"))
    }

    @Test
    fun `systemBarHeight 非沉浸形态两值均为 0`() {
        val json = JSONObject(JsResult.systemBarHeight(0.0, 0.0))
        assertEquals(0.0, json.getDouble("statusBarHeight"), 1e-9)
        assertEquals(0.0, json.getDouble("bottomSafeAreaHeight"), 1e-9)
    }
}
