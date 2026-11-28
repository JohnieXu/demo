package io.github.joniexu.jsbridgedemo.location

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.github.joniexu.jsbridgedemo.bridge.BridgeConfig
import java.lang.reflect.Proxy

/**
 * 高德定位档位（GCJ-02 直出）。
 *
 * 现状：高德定位 SDK 与个人 key **尚未接入**（外部等待项，见 HANDOFF 第三节）。
 * 因此本档位用反射方式调用 AMapLocationClient：
 * - SDK 不在 classpath 时 → 返回 AMAP_SDK_NOT_PRESENT，运行时可降级到系统定位/mock（AC-5 不被 key 阻塞）；
 * - SDK 在 classpath 时 → 走标准高德定位流程（待 key 就绪后真机验证）。
 *
 * 注意：本类不产生编译期依赖，新增 SDK 后无需改本文件。
 */
class AmapLocationProvider(
    private val context: Context,
    private val timeoutMs: Long = BridgeConfig.LOCATION_TIMEOUT_MS
) : LocationProvider {

    override val tier: LocationTier = LocationTier.AMAP

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun requestLocation(callback: (LocationResult) -> Unit) {
        val clientClass = try {
            Class.forName("com.amap.api.location.AMapLocationClient")
        } catch (e: Throwable) {
            null
        }
        if (clientClass == null) {
            callback(
                LocationResult.Failure(
                    "AMAP_SDK_NOT_PRESENT",
                    "高德定位 SDK 未接入（key 未就绪），请切换到系统定位或 mock 档位"
                )
            )
            return
        }

        // 回调必达：SDK 存在但迟迟无定位时，按超时回失败，禁止静默
        var settled = false
        fun settle(result: LocationResult) {
            if (settled) return
            settled = true
            mainHandler.removeCallbacksAndMessages(null)
            callback(result)
        }
        mainHandler.postDelayed({
            settle(LocationResult.Failure("AMAP_LOCATION_TIMEOUT", "高德定位超时（${timeoutMs}ms 内未返回定位）"))
        }, timeoutMs)

        try {
            AmapSdk.start(context) { longitude, latitude ->
                settle(
                    LocationResult.Success(
                        longitude = CoordinateConverter.round6(longitude),
                        latitude = CoordinateConverter.round6(latitude),
                        source = "amap"
                    )
                )
            }
        } catch (e: Throwable) {
            settle(LocationResult.Failure("AMAP_SDK_ERROR", "高德定位调用失败：${e.message}"))
        }
    }

    override fun release() {
        mainHandler.removeCallbacksAndMessages(null)
    }

    /** 反射封装的高德定位调用。 */
    private object AmapSdk {

        fun start(context: Context, onLocation: (Double, Double) -> Unit) {
            val clientClass = Class.forName("com.amap.api.location.AMapLocationClient")
            val optionClass = Class.forName("com.amap.api.location.AMapLocationClientOption")
            val modeClass = Class.forName("com.amap.api.location.AMapLocationClientOption\$AMapLocationMode")
            val listenerClass = Class.forName("com.amap.api.location.AMapLocationListener")
            val locationClass = Class.forName("com.amap.api.location.AMapLocation")

            val client = clientClass.getMethod("create", Context::class.java).invoke(null, context)
            val option = optionClass.getDeclaredConstructor().newInstance()
            val highAccuracy = modeClass.getField("Hight_Accuracy").get(null)
            optionClass.getMethod("setLocationMode", modeClass).invoke(option, highAccuracy)
            optionClass.getMethod("setOnceLocation", Boolean::class.javaPrimitiveType).invoke(option, true)

            val listener = Proxy.newProxyInstance(
                listenerClass.classLoader,
                arrayOf(listenerClass)
            ) { _, method, args ->
                if (method.name == "onLocationChanged" && args != null && args.isNotEmpty()) {
                    val location = args[0]
                    val longitude = locationClass.getMethod("getLongitude").invoke(location) as Double
                    val latitude = locationClass.getMethod("getLatitude").invoke(location) as Double
                    runCatching { clientClass.getMethod("destroy").invoke(client) }
                    onLocation(longitude, latitude)
                }
                null
            }

            clientClass.getMethod("setLocationOption", optionClass).invoke(client, option)
            clientClass.getMethod("setLocationListener", listenerClass).invoke(client, listener)
            clientClass.getMethod("startLocation").invoke(client)
        }
    }
}