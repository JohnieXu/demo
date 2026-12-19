package io.github.joniexu.jsbridgedemo.location

/**
 * 定位三档抽象：原生通道只依赖该接口，与具体定位来源解耦。
 *
 * 实现约定：requestLocation 必须在超时时间内**恰好回调一次**（成功或失败），禁止静默。
 */
interface LocationProvider {

    /** 档位标识（用于日志与状态展示）。 */
    val tier: LocationTier

    /** 请求一次实时定位（禁止返回缓存定位）。 */
    fun requestLocation(callback: (LocationResult) -> Unit)

    /** 释放资源（如已注册的定位监听）。 */
    fun release() = Unit
}

/** 定位结果：成功携带 GCJ-02 浮点度数经纬度，失败携带错误码与说明。 */
sealed class LocationResult {
    data class Success(
        val longitude: Double,
        val latitude: Double,
        val source: String,
        /** 城市中文名（v2 §4.2 我方必需字段）；JSD-002 D4：本次不做逆地理，各档位默认空串。 */
        val city: String = ""
    ) : LocationResult()

    data class Failure(
        val code: String,
        val message: String
    ) : LocationResult()
}