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
