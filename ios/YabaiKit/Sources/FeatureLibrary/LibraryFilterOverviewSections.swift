import YabaiUI

/// "41 · 12 read", "9 · all read", or the count alone before any is read.
func libraryFilterSeriesLine(_ total: Int?, _ read: Int) -> String? {
  guard let total else { return nil }
  if read <= 0 { return appCount(Int32(clamping: total)) }
  if read >= total { return "\(appCount(Int32(clamping: total))) · all read" }
  return "\(appCount(Int32(clamping: total))) · \(appCount(Int32(clamping: read))) read"
}
