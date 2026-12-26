import YabaiUI

func libraryFilterSeriesLine(_ total: Int?, _ read: Int) -> String? {
    guard let total else { return nil }
    if read <= 0 { return bookCountLabel(count: total) }
    let count = appCount(Int32(clamping: total))
    if read >= total { return "All \(count) read" }
    return "\(appCount(Int32(clamping: read))) of \(count) read"
}
