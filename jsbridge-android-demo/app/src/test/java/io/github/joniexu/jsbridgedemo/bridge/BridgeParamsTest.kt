package io.github.joniexu.jsbridgedemo.bridge

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * BridgeParams 入参解析单测（开发方案 §10 单测矩阵）。
 *
 * 口径：pushWindow 的 url / headers / interceptUrls 契约外类型显式回 -3（参考实现应让宿主方看到契约错误）；
 * closeWhenLaunch 仅 Boolean true 生效；makePhoneCall 兼容对象与裸字符串。
 */
class BridgeParamsTest {

    private fun ok(json: String): BridgeParams.PushWindow.Ok =
        BridgeParams.pushWindow(json) as BridgeParams.PushWindow.Ok

    private fun invalid(json: String): BridgeParams.PushWindow.Invalid =
        BridgeParams.pushWindow(json) as BridgeParams.PushWindow.Invalid

    // ---------- setSystemBarStyle（v3 §4.6，JSD-005） ----------

    @Test
    fun `systemBarStyle dark 为 boolean 时原样解析`() {
        assertEquals(true, BridgeParams.systemBarStyle("""{"dark":true}"""))
        assertEquals(false, BridgeParams.systemBarStyle("""{"dark":false}"""))
    }

    @Test
    fun `systemBarStyle 缺 dark 或值为 null 时回 null`() {
        assertNull(BridgeParams.systemBarStyle("""{}"""))
        assertNull(BridgeParams.systemBarStyle("""{"dark":null}"""))
        assertNull(BridgeParams.systemBarStyle("""{"other":1}"""))
    }

    @Test
    fun `systemBarStyle dark 非 boolean 时回 null（契约外类型显式报错）`() {
        assertNull(BridgeParams.systemBarStyle("""{"dark":"true"}"""))
        assertNull(BridgeParams.systemBarStyle("""{"dark":1}"""))
    }

    @Test
    fun `systemBarStyle 空、非法 JSON 或 null 入参回 null`() {
        assertNull(BridgeParams.systemBarStyle(null))
        assertNull(BridgeParams.systemBarStyle(""))
        assertNull(BridgeParams.systemBarStyle("not-json"))
    }

    // ---------- pushWindow ----------

    @Test
    fun `pushWindow 仅传 url 时取默认前缀、空 headers、不自动关窗`() {
        val r = ok("""{"url":"https://demo.local/pay-transit.html"}""")
        assertEquals("https://demo.local/pay-transit.html", r.url)
        assertNull(r.title)
        assertTrue(r.headers.isEmpty())
        assertEquals(BridgeConfig.DEFAULT_INTERCEPT_PREFIXES, r.interceptPrefixes)
        assertFalse(r.closeWhenLaunch)
    }

    @Test
    fun `pushWindow 全字段按契约解析且 headers 值转为字符串`() {
        val r = ok(
            """{"url":"https://ts-h5.ourtour.com/h5-pay/x?a=1","title":"收银台",
                "headers":{"Referer":"https://ts-h5.ourtour.com/","X-Trace":123},
                "interceptUrls":["weixin"],"closeWhenLaunch":true}"""
        )
        assertEquals("收银台", r.title)
        assertEquals("https://ts-h5.ourtour.com/", r.headers["Referer"])
        assertEquals("123", r.headers["X-Trace"])
        assertEquals(listOf("weixin"), r.interceptPrefixes)
        assertTrue(r.closeWhenLaunch)
    }

    @Test
    fun `pushWindow interceptUrls 空数组原样生效`() {
        assertTrue(ok("""{"url":"https://demo.local/x","interceptUrls":[]}""").interceptPrefixes.isEmpty())
    }

    @Test
    fun `pushWindow interceptUrls null 等价于未传`() {
        assertEquals(
            BridgeConfig.DEFAULT_INTERCEPT_PREFIXES,
            ok("""{"url":"https://demo.local/x","interceptUrls":null}""").interceptPrefixes
        )
    }

    @Test
    fun `pushWindow interceptUrls 非数组回 -3`() {
        val r = invalid("""{"url":"https://demo.local/x","interceptUrls":"weixin"}""")
        assertEquals(JsResult.CODE_PARAM, r.code)
        assertTrue(r.errorMessage.contains("interceptUrls"))
    }

    @Test
    fun `pushWindow headers 非对象回 -3`() {
        val r = invalid("""{"url":"https://demo.local/x","headers":"Referer"}""")
        assertEquals(JsResult.CODE_PARAM, r.code)
        assertTrue(r.errorMessage.contains("headers"))
    }

    @Test
    fun `pushWindow url 为空、非 http 或 file 均回 -3`() {
        assertEquals(JsResult.CODE_PARAM, invalid("""{}""").code)
        assertEquals(JsResult.CODE_PARAM, invalid("""{"url":""}""").code)
        assertEquals(JsResult.CODE_PARAM, invalid("""{"url":"javascript:alert(1)"}""").code)
        assertEquals(JsResult.CODE_PARAM, invalid("""{"url":"file:///android_asset/test.html"}""").code)
    }

    @Test
    fun `pushWindow 含中文或空格的 http 链接不因严格 URI 解析被误判`() {
        val r = ok("""{"url":"https://ts-h5.ourtour.com/h5-pay/收银台?name=中旅 疗休养"}""")
        assertEquals("https://ts-h5.ourtour.com/h5-pay/收银台?name=中旅 疗休养", r.url)
        assertEquals(JsResult.CODE_PARAM, invalid("""{"url":"HTTPS://"}""").code)
        // 首尾空白会被 trim（交给 WebView 前规范化），不算契约违规
        assertEquals("https://x.y", ok("""{"url":" https://x.y "}""").url)
    }

    @Test
    fun `pushWindow closeWhenLaunch 非布尔按 false`() {
        assertFalse(ok("""{"url":"https://demo.local/x","closeWhenLaunch":"true"}""").closeWhenLaunch)
        assertFalse(ok("""{"url":"https://demo.local/x","closeWhenLaunch":1}""").closeWhenLaunch)
    }

    // ---------- makePhoneCall / setClipboard ----------

    @Test
    fun `number 兼容对象与裸字符串且缺失回空`() {
        assertEquals("10086", BridgeParams.number("""{"number":"10086"}"""))
        assertEquals("400-600-8888", BridgeParams.number(""""400-600-8888""""))
        assertEquals("", BridgeParams.number("""{}"""))
        assertEquals("", BridgeParams.number("not json"))
        assertEquals("", BridgeParams.number(null))
    }

    @Test
    fun `string 取字段并去除首尾空白`() {
        assertEquals("abc", BridgeParams.string("""{"text":"  abc  "}""", "text"))
        assertEquals("", BridgeParams.string("""{"text":"x"}""", "title"))
    }

    // ---------- openMapNavigation / openShare ----------

    @Test
    fun `mapNavigation 数值合法则解析、字符串或缺失回 null`() {
        val r = BridgeParams.mapNavigation("""{"name":"厦门市人民政府","latitude":24.4798,"longitude":118.0894,"coordType":"gcj02"}""")
        requireNotNull(r)
        assertEquals("厦门市人民政府", r.name)
        assertEquals(24.4798, r.latitude, 1e-9)
        assertEquals(118.0894, r.longitude, 1e-9)
        assertEquals("gcj02", r.coordType)
        assertNull(BridgeParams.mapNavigation("""{"latitude":"24.5","longitude":118.1}"""))
        assertNull(BridgeParams.mapNavigation("""{"latitude":24.5}"""))
        assertNull(BridgeParams.mapNavigation("{}"))
    }

    @Test
    fun `share 缺 message 或 actionUrl 回 null`() {
        assertNull(BridgeParams.share("""{"message":"hi"}"""))
        assertNull(BridgeParams.share("""{"actionUrl":"https://x"}"""))
        val r = requireNotNull(BridgeParams.share("""{"title":"t","message":"m","actionUrl":"https://x","icon":"https://i.png"}"""))
        assertEquals("m", r.message)
        assertEquals("https://x", r.actionUrl)
        assertEquals("https://i.png", r.icon)
    }
}
