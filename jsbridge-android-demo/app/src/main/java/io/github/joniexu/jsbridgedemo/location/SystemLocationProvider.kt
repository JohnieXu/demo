package io.github.joniexu.jsbridgedemo.location

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig

/**
 * 系统定位档位：LocationManager 实时定位 + WGS84→GCJ-02 转换。
 *
 * - 契约要求**实时**定位（禁止返回缓存定位），因此只使用 requestLocationUpdates，不读 getLastKnownLocation。
 * - 契约要求 4 秒内必须返回，超时按失败回调（error = "1"）。
 */
class SystemLocationProvider(
    private val context: Context,
    private val timeoutMs: Long = BridgeConfig.LOCATION_TIMEOUT_MS
) : LocationProvider {

    override val tier: LocationTier = LocationTier.SYSTEM

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun requestLocation(callback: (LocationResult) -> Unit) {
        val locationManager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (locationManager == null) {
            callback(LocationResult.Failure("LOCATION_SERVICE_UNAVAILABLE", "系统定位服务不可用"))
            return
        }

        val granted = context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) {
            callback(LocationResult.Failure("PERMISSION_DENIED", "未授予定位权限（契约约定拒绝授权时按失败回调）"))
            return
        }

        val enabledProviders = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER
        ).filter { runCatching { locationManager.isProviderEnabled(it) }.getOrDefault(false) }

        if (enabledProviders.isEmpty()) {
            callback(LocationResult.Failure("LOCATION_DISABLED", "系统定位未开启（无可用 provider）"))
            return
        }

        var settled = false
        var listener: LocationListener? = null

        fun finish(result: LocationResult) {
            if (settled) return
            settled = true
            mainHandler.removeCallbacksAndMessages(null)
            listener?.let { runCatching { locationManager.removeUpdates(it) } }
            callback(result)
        }

        val fixListener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                val rawLon = location.longitude
                val rawLat = location.latitude
                val gcj = CoordinateConverter.wgs84ToGcj02(rawLon, rawLat)
                finish(
                    LocationResult.Success(
                        longitude = CoordinateConverter.round6(gcj[0]),
                        latitude = CoordinateConverter.round6(gcj[1]),
                        source = "system(${location.provider})"
                    )
                )
            }

            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit

            override fun onProviderEnabled(provider: String) = Unit

            override fun onProviderDisabled(provider: String) = Unit
        }
        listener = fixListener

        enabledProviders.forEach { provider ->
            runCatching {
                locationManager.requestLocationUpdates(
                    provider,
                    0L,
                    0f,
                    fixListener,
                    Looper.getMainLooper()
                )
            }
        }

        mainHandler.postDelayed({
            finish(LocationResult.Failure("LOCATION_TIMEOUT", "定位超时（${timeoutMs}ms 内未取到实时定位）"))
        }, timeoutMs)
    }

    override fun release() {
        mainHandler.removeCallbacksAndMessages(null)
    }
}