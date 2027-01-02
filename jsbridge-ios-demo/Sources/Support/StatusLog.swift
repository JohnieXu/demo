import Foundation

/// 容器调试日志（对齐 Android `StatusLog`）：环形缓冲 + 时间戳 + 未读计数 + 同步系统日志。
///
/// 职责边界：只管日志缓冲与未读状态，不持有任何 View；面板 / 徽标的 UI 刷新由容器切主线程完成。
/// `append` 可能来自 WebKit / 定位回调：缓冲与时间格式化在同一把锁内（DateFormatter 非线程安全故不跨线程共享）。
final class StatusLog {
    static let defaultCapacity = 200

    private let capacity: Int
    private let clock: () -> Date
    private let logcat: (String) -> Void
    private let lock = NSLock()
    private let timeFormat: DateFormatter
    private var lines: [String] = []

    /// 面板关闭期间新增的日志条数（打开面板时调用 `markRead` 清零）。
    private(set) var unreadCount = 0

    init(
        capacity: Int = StatusLog.defaultCapacity,
        clock: @escaping () -> Date = { Date() },
        logcat: @escaping (String) -> Void = { NSLog("[JSBridge] %@", $0) }
    ) {
        self.capacity = max(1, capacity)
        self.clock = clock
        self.logcat = logcat
        self.timeFormat = DateFormatter()
        timeFormat.locale = Locale(identifier: "en_US_POSIX")
        timeFormat.timeZone = .current
        timeFormat.dateFormat = "HH:mm:ss"
    }

    /// 当前缓冲行数（≤ capacity）。
    var size: Int {
        lock.lock()
        defer { lock.unlock() }
        return lines.count
    }

    /// 追加一行：`[HH:mm:ss] message`；空消息忽略；同步写系统日志（原始消息，不含时间戳）。
    func append(_ message: String) {
        guard !message.isEmpty else { return }
        logcat(message)
        lock.lock()
        defer { lock.unlock() }
        lines.append("[\(timeFormat.string(from: clock()))] \(message)")
        if lines.count > capacity { lines.removeFirst(lines.count - capacity) }
        unreadCount += 1
    }

    /// 缓冲快照（不可变副本，供面板渲染）。
    func snapshot() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return lines
    }

    /// 清空缓冲并重置未读。
    func clear() {
        lock.lock()
        defer { lock.unlock() }
        lines.removeAll()
        unreadCount = 0
    }

    /// 打开面板时调用：未读清零，缓冲保留。
    func markRead() {
        lock.lock()
        defer { lock.unlock() }
        unreadCount = 0
    }
}

/// 面板副标题用的 URL 简写（对齐 Android `UrlDisplay`）：去协议前缀；内置页面缩写为 `assets/<name>`；去末尾 `/`；空值返回空串。
/// 纯函数，可单测。
enum UrlDisplay {
    private static let schemePattern = try! NSRegularExpression(pattern: "^[A-Za-z][A-Za-z0-9+.-]*://", options: [])

    static func short(_ raw: String?) -> String {
        let url = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if url.isEmpty { return "" }

        let range = NSRange(url.startIndex..., in: url)
        var text = schemePattern.stringByReplacingMatches(in: url, options: [], range: range, withTemplate: "")
        while text.hasPrefix("/") { text.removeFirst() }

        // iOS 内置页面：.../JsBridgeIOSDemo.app/test.html → assets/test.html
        if let appRange = text.range(of: ".app/", options: .backwards) {
            text = "assets/" + text[appRange.upperBound...]
        } else if text.hasPrefix("android_asset/") {
            // 与 Android 口径一致（虚拟主机 / 日志中出现的 asset 路径）
            text = "assets/" + text.dropFirst("android_asset/".count)
        }

        while text.hasSuffix("/") { text.removeLast() }
        return String(text)
    }
}
