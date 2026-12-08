/// Locale.US grouping, including negative values; no locale-sensitive NumberFormatter state.
/// Only this pure function is slice 47. The tab-pill view belongs to part 2.
public func appCount(_ count: Int32) -> String {
    let digits = Array(String(count.magnitude))
    var result = count < 0 ? "-" : ""
    for (index, digit) in digits.enumerated() {
        if index > 0 && (digits.count - index).isMultiple(of: 3) { result.append(",") }
        result.append(digit)
    }
    return result
}
