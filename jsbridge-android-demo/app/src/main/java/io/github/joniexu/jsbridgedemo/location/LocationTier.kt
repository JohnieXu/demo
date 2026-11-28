package io.github.joniexu.jsbridgedemo.location

/**
 * 定位档位（开发方案 §7 TASK-D02）。
 *
 * - MOCK：固定坐标兜底，永不失败（除显式异常），用于无权限/无定位源时打通桥链路（AC-5）。
 * - SYSTEM：系统 LocationManager 定位 + WGS84→GCJ-02 转换。
 * - AMAP：高德定位 SDK（GCJ-02 直出）。当前 SDK 与 key 未就绪，运行时降级并回报明确错误。
 */
enum class LocationTier(val label: String) {
    MOCK("mock 固定坐标"),
    SYSTEM("系统定位 + GCJ02 转换"),
    AMAP("高德 SDK（key 未就绪）");

    companion object {
        fun fromName(value: String?): LocationTier =
            values().firstOrNull { it.name.equals(value, ignoreCase = true) } ?: MOCK
    }
}