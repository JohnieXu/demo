import Foundation

/// `pushWindow` 新窗口原生导航栏规则（对齐 Android `NavBarPolicy`，开发方案 §3.6 / PRD 流程 7）。
///
/// 五级优先级（从高到低）：
///  ① 容器总闸关            → 无栏
///  ② url query `hideBar=1` → 无栏（覆盖 title；中旅口径：收银台 / 自绘导航页）
///  ③ `title` 非空          → 有栏，标题 = title（中旅 OPEN_PAGE 同构主路径）
///  ④ url query `h5Title=1` → 有栏，标题取网页标题（v2 §4.3「未传时可取网页标题」）
///  ⑤ 其余                  → 无栏（中旅「不传 title 丢失导航头」同构）
///
/// 组合冲突：`title` + `hideBar=1` → 无栏（title 仅记日志）；`title` + `h5Title=1` → 标题 = title（显式 > 隐式）；
/// `hideBar=1` + `h5Title=1` → 无栏。纯函数，可单测；根窗口不走本规则（永不建栏）由 WindowStack 保证。
public enum NavBarPolicy {
    public static let queryHideBar = "hideBar"
    public static let queryH5Title = "h5Title"

    /// 解析结果：`show` 是否建栏；`title` 显式标题（h5Title 模式为 nil，由页面标题填充）；`followPageTitle` 是否持续跟随网页标题；`reason` 日志用原因。
    public struct Spec: Equatable {
        public let show: Bool
        public let title: String?
        public let followPageTitle: Bool
        public let reason: String

        public init(show: Bool, title: String?, followPageTitle: Bool, reason: String) {
            self.show = show
            self.title = title
            self.followPageTitle = followPageTitle
            self.reason = reason
        }
    }

    public static let noneMasterOff = Spec(show: false, title: nil, followPageTitle: false, reason: "总闸关")
    public static let noneHideBar = Spec(show: false, title: nil, followPageTitle: false, reason: "hideBar=1")
    public static let noneDefault = Spec(show: false, title: nil, followPageTitle: false, reason: "无 title / 无 query")

    public static func resolve(masterOn: Bool, title: String?, url: String) -> Spec {
        if !masterOn { return noneMasterOff }
        if queryFlag(url, queryHideBar) { return noneHideBar }
        let explicit = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let explicit, !explicit.isEmpty {
            return Spec(show: true, title: explicit, followPageTitle: false, reason: "title")
        }
        if queryFlag(url, queryH5Title) {
            return Spec(show: true, title: nil, followPageTitle: true, reason: "h5Title=1")
        }
        return noneDefault
    }

    /// 只认 `key=1`（值经 URL 解码后严格等于 "1"）；query 取 `?` 与 `#` 之间；畸形输入一律 false。
    public static func queryFlag(_ url: String, _ key: String) -> Bool {
        guard let questionMark = url.firstIndex(of: "?") else { return false }
        var query = url[url.index(after: questionMark)...]
        if let hash = query.firstIndex(of: "#") { query = query[..<hash] }
        if query.isEmpty { return false }
        return query.split(separator: "&", omittingEmptySubsequences: false).contains { pair in
            guard !pair.isEmpty else { return false }
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let pairKey = String(parts[0])
            let rawValue = parts.count > 1 ? String(parts[1]) : ""
            return pairKey == key && (rawValue.removingPercentEncoding ?? rawValue) == "1"
        }
    }
}
