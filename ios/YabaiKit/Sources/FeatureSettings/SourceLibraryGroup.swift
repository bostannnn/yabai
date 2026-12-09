import CoreModel

internal func failedCoversTitle(_ count: Int) -> String {
  count == 1 ? "1 cover didn't download" : "\(count) covers didn't download"
}

internal func failedCoversLine(_ titles: [String]) -> String {
  let distinct = distinctText(titles)
  let shown = distinct.prefix(2).joined(separator: ", ")
  let rest = distinct.count - 2
  return rest > 0 ? "\(shown) and \(rest) more" : shown
}
