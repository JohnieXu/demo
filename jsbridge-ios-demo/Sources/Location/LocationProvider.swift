import CoreLocation
import Foundation

/// 定位档位（对齐 Android `LocationTier`）。
///
/// - MOCK：固定坐标兜底，永不失败，用于无权限 / 无定位源时打通桥链路。
/// - SYSTEM：CLLocationManager 实时定位 + WGS84→GCJ-02 转换。
/// - AMAP：高德定位 SDK（GCJ-02 直出）。当前 SDK 与 key 未就绪，运行时降级并回报明确错误。
enum LocationTier: String, CaseIterable {
    case mock
    case system
    case amap

    var label: String {
        switch self {
        case .mock: return "mock 固定坐标"
        case .system: return "系统定位 + GCJ02 转换"
        case .amap: return "高德 SDK（key 未就绪）"
        }
    }
}

/// 定位结果：成功携带 GCJ-02 浮点度数经纬度，失败携带错误码与说明。
enum LocationResult {
    case success(longitude: Double, latitude: Double, source: String, city: String)
    case failure(code: String, message: String)
}

/// 定位三档抽象：原生通道只依赖该接口，与具体定位来源解耦。
/// 实现约定：requestLocation 必须在超时时间内**恰好回调一次**（成功或失败），禁止静默。
protocol LocationProvider: AnyObject {
    var tier: LocationTier { get }

    /// 请求一次实时定位（禁止返回缓存定位）。
    func requestLocation(callback: @escaping (LocationResult) -> Void)

    /// 释放资源（如已注册的定位监听）。命名避开 `release()`：NSObject 子类会与 ObjC 的 `release` 冲突导致见证歧义。
    func releaseResources()
}

extension LocationProvider {
    func releaseResources() {}
}

/// Mock 定位：固定坐标兜底档位（厦门市政府附近，GCJ-02 浮点度数）。
final class MockLocationProvider: LocationProvider {
    static let longitude = 118.089425
    static let latitude = 24.479833

    let tier = LocationTier.mock

    func requestLocation(callback: @escaping (LocationResult) -> Void) {
        callback(.success(longitude: Self.longitude, latitude: Self.latitude, source: "mock", city: ""))
    }
}

/// 高德档：SDK 与 key 未接入，按失败回调（回调必达）。
final class AmapLocationProvider: LocationProvider {
    let tier = LocationTier.amap

    func requestLocation(callback: @escaping (LocationResult) -> Void) {
        callback(.failure(code: "AMAP_SDK_UNAVAILABLE", message: "高德定位 SDK 与 key 未接入（iOS demo）"))
    }
}

/// 系统定位档位：CLLocationManager 实时定位 + WGS84→GCJ-02 转换。
///
/// - 契约要求**实时**定位（禁止返回缓存定位），因此只用 requestLocation，不读 cached locations。
/// - 契约要求 4 秒内必须返回，超时按失败回调（error = "1"）。
/// - 未授权不主动弹窗（与 Android 口径一致：由调试面板「授予定位权限」触发），直接按 PERMISSION_DENIED 回调。
final class SystemLocationProvider: NSObject, LocationProvider, CLLocationManagerDelegate {
    let tier = LocationTier.system

    private let manager = CLLocationManager()
    private let timeout: TimeInterval
    private var callback: ((LocationResult) -> Void)?
    private var timeoutWork: DispatchWorkItem?

    init(timeout: TimeInterval = BridgeConfig.locationTimeout) {
        self.timeout = timeout
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestLocation(callback: @escaping (LocationResult) -> Void) {
        guard self.callback == nil else {
            callback(.failure(code: "LOCATION_BUSY", message: "已有定位请求进行中"))
            return
        }
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            callback(.failure(
                code: "PERMISSION_DENIED",
                message: "未授予定位权限（请先在调试面板点「授予定位权限」；契约约定拒绝授权时按失败回调）"
            ))
            return
        }
        guard CLLocationManager.locationServicesEnabled() else {
            callback(.failure(code: "LOCATION_DISABLED", message: "系统定位服务未开启"))
            return
        }

        self.callback = callback
        let timeout = self.timeout
        let work = DispatchWorkItem { [weak self] in
            self?.finish(.failure(code: "LOCATION_TIMEOUT", message: "定位超时（\(Int(timeout * 1000))ms 内未取到实时定位）"))
        }
        timeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: work)
        manager.requestLocation()
    }

    func releaseResources() {
        timeoutWork?.cancel()
        timeoutWork = nil
        callback = nil
    }

    /// 恰好回调一次：首次结果（成功 / 失败 / 超时）后清理监听与定时器。
    private func finish(_ result: LocationResult) {
        guard let callback = callback else { return }
        self.callback = nil
        timeoutWork?.cancel()
        timeoutWork = nil
        callback(result)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let gcj = CoordinateConverter.wgs84ToGcj02(longitude: location.coordinate.longitude, latitude: location.coordinate.latitude)
        finish(.success(
            longitude: CoordinateConverter.round6(gcj.longitude),
            latitude: CoordinateConverter.round6(gcj.latitude),
            source: "system(corelocation)",
            city: ""
        ))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(.failure(code: "LOCATION_ERROR", message: error.localizedDescription))
    }
}

/// WGS84 → GCJ-02 坐标转换（公开算法，源自公开流传的国测局偏移算法实现；与 Android 实现同口径）。
///
/// 契约要求：系统定位（WGS-84）必须转成 GCJ-02 后再回传，否则高德地图起点会偏移。
enum CoordinateConverter {
    private static let a = 6378245.0 // 克拉索夫斯基椭球长半轴
    private static let ee = 0.00669342162296594323 // 偏心率平方

    /// WGS84 → GCJ02，返回 GCJ-02 浮点度数。
    static func wgs84ToGcj02(longitude: Double, latitude: Double) -> (longitude: Double, latitude: Double) {
        if outOfChina(longitude: longitude, latitude: latitude) { return (longitude, latitude) }

        var dLat = transformLat(longitude - 105.0, latitude - 35.0)
        var dLon = transformLon(longitude - 105.0, latitude - 35.0)
        let radLat = latitude / 180.0 * Double.pi
        var magic = sin(radLat)
        magic = 1 - ee * magic * magic
        let sqrtMagic = sqrt(magic)
        dLat = (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * Double.pi)
        dLon = (dLon * 180.0) / (a / sqrtMagic * cos(radLat) * Double.pi)
        return (longitude + dLon, latitude + dLat)
    }

    /// 精度截断：6 位小数是**上限非定长**（多位截断、不足不补零），禁止 ×10⁶ 整型。
    static func round6(_ value: Double) -> Double {
        (value * 1_000_000.0).rounded() / 1_000_000.0
    }

    private static func outOfChina(lon: Double, lat: Double) -> Bool {
        !(lon > 73.66 && lon < 135.05 && lat > 3.86 && lat < 53.55)
    }

    private static func transformLat(_ x: Double, _ y: Double) -> Double {
        var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * Double.pi) + 20.0 * sin(2.0 * x * Double.pi)) * 2.0 / 3.0
        ret += (20.0 * sin(y * Double.pi) + 40.0 * sin(y / 3.0 * Double.pi)) * 2.0 / 3.0
        ret += (160.0 * sin(y / 12.0 * Double.pi) + 320.0 * sin(y * Double.pi / 30.0)) * 2.0 / 3.0
        return ret
    }

    private static func transformLon(_ x: Double, _ y: Double) -> Double {
        var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * Double.pi) + 20.0 * sin(2.0 * x * Double.pi)) * 2.0 / 3.0
        ret += (20.0 * sin(x * Double.pi) + 40.0 * sin(3.0 * x * Double.pi)) * 2.0 / 3.0
        ret += (150.0 * sin(x / 12.0 * Double.pi) + 300.0 * sin(x / 30.0 * Double.pi)) * 2.0 / 3.0
        return ret
    }
}
