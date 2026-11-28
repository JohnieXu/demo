package io.github.joniexu.jsbridgedemo.location

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * WGS84 → GCJ-02 坐标转换（公开算法，源自公开流传的国测局偏移算法实现）。
 *
 * 契约要求：系统定位（WGS-84）必须转成 GCJ-02 后再回传，否则高德地图起点会偏移。
 * 说明：坐标加密属公开算法，本实现仅用于坐标口径对齐。
 */
object CoordinateConverter {

    private const val A = 6378245.0          // 克拉索夫斯基椭球长半轴
    private const val EE = 0.00669342162296594323 // 偏心率平方

    /**
     * WGS84 → GCJ02。
     * @return [longitude, latitude]，GCJ-02 浮点度数
     */
    fun wgs84ToGcj02(longitude: Double, latitude: Double): DoubleArray {
        if (outOfChina(longitude, latitude)) return doubleArrayOf(longitude, latitude)

        var dLat = transformLat(longitude - 105.0, latitude - 35.0)
        var dLon = transformLon(longitude - 105.0, latitude - 35.0)
        val radLat = latitude / 180.0 * PI
        var magic = sin(radLat)
        magic = 1 - EE * magic * magic
        val sqrtMagic = sqrt(magic)
        dLat = (dLat * 180.0) / ((A * (1 - EE)) / (magic * sqrtMagic) * PI)
        dLon = (dLon * 180.0) / (A / sqrtMagic * cos(radLat) * PI)
        return doubleArrayOf(longitude + dLon, latitude + dLat)
    }

    /** 精度截断：6 位小数是**上限非定长**（多位截断、不足不补零），禁止 ×10⁶ 整型。 */
    fun round6(value: Double): Double = Math.round(value * 1_000_000.0) / 1_000_000.0

    private fun outOfChina(lon: Double, lat: Double): Boolean =
        !(lon > 73.66 && lon < 135.05 && lat > 3.86 && lat < 53.55)

    private fun transformLat(x: Double, y: Double): Double {
        var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * PI) + 20.0 * sin(2.0 * x * PI)) * 2.0 / 3.0
        ret += (20.0 * sin(y * PI) + 40.0 * sin(y / 3.0 * PI)) * 2.0 / 3.0
        ret += (160.0 * sin(y / 12.0 * PI) + 320 * sin(y * PI / 30.0)) * 2.0 / 3.0
        return ret
    }

    private fun transformLon(x: Double, y: Double): Double {
        var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * PI) + 20.0 * sin(2.0 * x * PI)) * 2.0 / 3.0
        ret += (20.0 * sin(x * PI) + 40.0 * sin(3.0 * x * PI)) * 2.0 / 3.0
        ret += (150.0 * sin(x / 12.0 * PI) + 300.0 * sin(x / 30.0 * PI)) * 2.0 / 3.0
        return ret
    }
}