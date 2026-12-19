package io.github.joniexu.jsbridgedemo.ui

import org.junit.Assert.assertEquals
import org.junit.Test

/** JSD-004：面板副标题 URL 简写（开发方案 §3.5 / §11 单测矩阵）。 */
class UrlDisplayTest {

    @Test
    fun `https 前缀去除且保留路径与末尾斜杠去除`() {
        assertEquals("ts-h5.ourtour.com/h5-wellness", UrlDisplay.short("https://ts-h5.ourtour.com/h5-wellness/"))
    }

    @Test
    fun `http 带端口与路径原样保留`() {
        assertEquals("101.132.149.149:8080/x", UrlDisplay.short("http://101.132.149.149:8080/x"))
    }

    @Test
    fun `asset 虚拟路径缩写为 assets`() {
        assertEquals("assets/test.html", UrlDisplay.short("file:///android_asset/test.html"))
    }

    @Test
    fun `空与 null 返回空串`() {
        assertEquals("", UrlDisplay.short(null))
        assertEquals("", UrlDisplay.short("   "))
    }

    @Test
    fun `无协议原样返回`() {
        assertEquals("demo.local/pay-transit.html", UrlDisplay.short("demo.local/pay-transit.html"))
    }
}