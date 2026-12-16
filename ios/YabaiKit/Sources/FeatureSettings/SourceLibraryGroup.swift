import CoreModel

internal func failedCoversTitle(_ count: Int) -> String {
  count == 1 ? "1 cover didn't download" : "\(count) covers didn't download"
}

internal func failedCoversLine(_ titles: [String], total: Int? = nil) -> String {
  let distinct = distinctText(titles)
  let shown = distinct.prefix(2).joined(separator: ", ")
  let rest = (total ?? distinct.count) - distinct.prefix(2).count
  return rest > 0 ? "\(shown) and \(rest) more" : shown
}
