/// Pure sizing rules of JournalGridLayouts.kt. The iPhone does not draw the tablet's split
/// panels; calendar weeks use the kit's equal-row Layout. These pixel rules retain Kotlin's
/// rounding remainder and the stack's intentional overflow when constrained below natural height.
struct JournalSplitRowPolicy {
  let weights: [Int]
  let gap: Int
  func widths(total: Int, count: Int) -> [Int] {
    let shares = Array(weights.prefix(max(0, count)))
    guard !shares.isEmpty else { return [] }
    let free = max(0, total - gap * (shares.count - 1)), sum = max(1, shares.reduce(0, +))
    var result = shares.map { free * $0 / sum }
    if let last = result.indices.last { result[last] += free - result.reduce(0, +) }
    return result
  }
  func rowHeight(totalWidth: Int, count: Int, intrinsicHeight: (Int, Int) -> Int) -> Int {
    widths(total: totalWidth, count: count).enumerated().map { intrinsicHeight($0.offset, $0.element) }.max() ?? 0
  }
  func intrinsicWidth(_ childWidths: [Int]) -> Int { childWidths.reduce(0, +) + gap * max(0, childWidths.count - 1) }
  func height(natural: Int, minimum: Int, maximum: Int?) -> Int { min(max(natural, minimum), maximum ?? Int.max) }
}
struct JournalStackPolicy {
  let gap: Int
  func intrinsicHeight(_ heights: [Int]) -> Int { heights.reduce(0, +) + gap * max(0, heights.count - 1) }
  func intrinsicWidth(_ widths: [Int]) -> Int { widths.max() ?? 0 }
  func measure(heights: [Int], minimum: Int = 0, maximum: Int? = nil) -> (height: Int, children: [Int]) {
    let natural = intrinsicHeight(heights)
    let height = min(max(natural, minimum), maximum ?? Int.max)
    let extra = max(0, height - natural), share = heights.isEmpty ? 0 : extra / heights.count
    return (height, heights.enumerated().map { index, value in
      value + (index == heights.count - 1 ? extra - share * (heights.count - 1) : share)
    })
  }
}
