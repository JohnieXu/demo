package io.github.joniexu.jsbridgedemo.location

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * WGS84 -> GCJ-02 转换单测。
 *
 * 背景：Phase4 评审发现 F-3 —— 中国境内偏移分支此前未被数值验证
 * （模拟器定位在境外，走 outOfChina 原值返回）。
 *
 * 参考值来源：按公开的 GCJ-02 公式**独立实现**一份参考计算器交叉核对
 * （与本工程 Kotlin 实现分开编写），两者逐位一致；
 * 因此下列期望值即公开规范算法对该输入的输出，容差取 1e-6。
 */
class CoordinateConverterTest {

    /** 境内典型点应产生符合 GCJ-02 量级的偏移（东偏、北/南移，随地点而异）。 */
    @Test
    fun `domesticPointShouldShiftByGcj02Magnitude`() {
        val cases = listOf(
            Triple("天安门", 116.397128, 39.916527),
            Triple("上海东方明珠", 121.4737, 31.2304),
            Triple("厦门", 118.0894, 24.4798)
        )
        for ((name, lon, lat) in cases) {
            val result = CoordinateConverter.wgs84ToGcj02(lon, lat)
            val dLon = result[0] - lon
            val dLat = result[1] - lat
            assertTrue("$name 经度偏移量异常：dLon=$dLon", kotlin.math.abs(dLon) in 0.0005..0.02)
            assertTrue("$name 纬度偏移量异常：dLat=$dLat", kotlin.math.abs(dLat) in 0.0005..0.02)
        }
    }

    /** 境内坐标应与公开规范算法的输出逐位一致（独立实现交叉核对，容差 1e-6）。 */
    @Test
    fun `domesticPointShouldMatchCanonicalAlgorithmOutput`() {
        val beijing = CoordinateConverter.wgs84ToGcj02(116.397128, 39.916527)
        assertEquals(116.403733, beijing[0], 1e-6)
        assertEquals(39.917931, beijing[1], 1e-6)

        val shanghai = CoordinateConverter.wgs84ToGcj02(121.4737, 31.2304)
        assertEquals(121.478232, shanghai[0], 1e-6)
        assertEquals(31.228458, shanghai[1], 1e-6)

        val xiamen = CoordinateConverter.wgs84ToGcj02(118.0894, 24.4798)
        assertEquals(118.093942, xiamen[0], 1e-6)
        assertEquals(24.477153, xiamen[1], 1e-6)
    }

    /** 境外坐标不做偏移（原值返回）。 */
    @Test
    fun `overseasPointShouldStayUnchanged`() {
        val newYork = CoordinateConverter.wgs84ToGcj02(-74.0060, 40.7128)
        assertEquals(-74.0060, newYork[0], 1e-9)
        assertEquals(40.7128, newYork[1], 1e-9)
    }

    /** 转换结果必须与输入不同（防止算法退化为恒等映射）。 */
    @Test
    fun `domesticResultShouldDifferFromInput`() {
        val result = CoordinateConverter.wgs84ToGcj02(118.0894, 24.4798)
        assertNotEquals(118.0894, result[0], 1e-9)
        assertNotEquals(24.4798, result[1], 1e-9)
    }

    /** 转换必须是确定性的（同一输入两次结果一致）。 */
    @Test
    fun `conversionShouldBeDeterministic`() {
        val a = CoordinateConverter.wgs84ToGcj02(118.0894, 24.4798)
        val b = CoordinateConverter.wgs84ToGcj02(118.0894, 24.4798)
        assertEquals(a[0], b[0], 0.0)
        assertEquals(a[1], b[1], 0.0)
    }

    /** 6 位小数是精度上限：多位截断、不足不补零；禁止 x10^6 整型。 */
    @Test
    fun `round6ShouldCapAtSixDecimals`() {
        assertEquals(118.089426, CoordinateConverter.round6(118.0894256789), 1e-9)
        assertEquals(24.479833, CoordinateConverter.round6(24.479833), 1e-9)
        assertEquals(0.0, CoordinateConverter.round6(0.0), 1e-9)
        // 不足 6 位不补零；禁止 x10^6 整型：经纬度必须落在合法区间内
        assertEquals(118.089425, CoordinateConverter.round6(118.089425), 1e-9)
        assertTrue(CoordinateConverter.round6(118.089425) < 180)
        assertTrue(CoordinateConverter.round6(24.479833) < 90)
    }
}
