import CoreModel

func buildEpubPercentLabel(_ progress: Double) throws -> String {
    "\(clamped(try epubRoundToInt(clamped(progress, 0, 1) * 100), 0, 100))%"
}
func epubDockProgress(progress: Double, position: Int, pageCount: Int) -> Double {
    let progress = clamped(progress, 0, 1)
    if position <= 0 || pageCount <= 0 { return progress }
    return position >= pageCount ? 1 : min(progress, BeforeLastPageMaxProgress)
}
private let BeforeLastPageMaxProgress = 0.994
func buildEpubDockPositionLabel(position: Int, pageCount: Int) -> String {
    if position > 0 && pageCount > 0 { return "p. \(position) / \(pageCount)" }
    if pageCount > 0 { return "\(pageCount) pages" }
    return position > 0 ? "p. \(position)" : ""
}

/// Readium can assign both columns the same position. Only report an actual range.
func epubPositionCounter(_ page: Int, total: Int, second: Int?) -> String {
    guard page > 0 else { return total > 0 ? "\(total) pages" : "" }
    guard total > 0 else { return String(page) }
    if let second, second > page, second <= total { return "\(page)–\(second) / \(total)" }
    return "\(page) / \(total)"
}

/// A repeated or missing second column leaves the leading page as the last visible one.
func epubLastVisiblePage(_ page: Int, total: Int, second: Int?) -> Int {
    guard page > 0, let second, second >= page, second <= total else { return page }
    return second
}

func epubFolioLabel(_ page: Int, total: Int, second: Int?) -> String? {
    guard page > 0, page <= total else { return nil }
    return "\(epubPositionCounter(page, total: total, second: second))\u{2003} · \u{2003}\(total - epubLastVisiblePage(page, total: total, second: second)) left"
}
