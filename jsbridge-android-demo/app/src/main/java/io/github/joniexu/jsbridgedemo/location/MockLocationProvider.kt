package io.github.joniexu.jsbridgedemo.location

/**
 * Mock 定位：固定坐标兜底档位。
 *
 * 坐标为 GCJ-02 浮点度数（厦门市中心附近），用于无权限/无定位源时打通桥链路（AC-5）。
 */
class MockLocationProvider : LocationProvider {

    override val tier: LocationTier = LocationTier.MOCK

    override fun requestLocation(callback: (LocationResult) -> Unit) {
        callback(LocationResult.Success(MOCK_LONGITUDE, MOCK_LATITUDE, "mock"))
    }

    companion object {
        /** 厦门市政府附近，GCJ-02 浮点度数。 */
        const val MOCK_LONGITUDE = 118.089425
        const val MOCK_LATITUDE = 24.479833
    }
}