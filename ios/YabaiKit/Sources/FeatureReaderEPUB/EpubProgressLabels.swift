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

/// Loop counts from the leading page even when the next position is visible.
func epubFolioLabel(_ page: Int, total: Int, second: Int?) -> String? {
    guard page > 0, page <= total else { return nil }
    return "\(epubPositionCounter(page, total: total, second: second))\u{2003} · \u{2003}\(total - page) left"
}
