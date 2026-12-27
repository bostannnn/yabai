import CoreModel

package func readerSeekPage(_ fraction: Float, _ count: Int) -> Int {
    guard count > 1, !fraction.isNaN else { return 0 }
    let page = (clamped(fraction, 0, 1) * Float(count - 1)).rounded()
    return min(Int(exactly: page) ?? (count - 1), count - 1)
}

package func readerPagePosition(_ index: Int, _ count: Int) -> Float {
    count > 1 ? Float(clamped(index, 0, count - 1)) / Float(count - 1) : 0
}

package func readerPagePercent(_ index: Int, _ count: Int) -> Float {
    count > 0 ? Float(clamped(index, 0, count - 1) + 1) / Float(count) : 0
}

package func readerDockProgress(progress: Double, position: Int, pageCount: Int) -> Double {
    let progress = clamped(progress, 0, 1)
    guard position > 0, pageCount > 0 else { return progress }
    // A percentage before the last page must round to at most 99%.
    return position >= pageCount ? 1 : min(progress, 0.994)
}

package func readerPagePercentLabel(_ index: Int, _ count: Int) -> String {
    let progress = readerDockProgress(
        progress: Double(readerPagePercent(index, count)), position: index &+ 1, pageCount: count)
    return "\(Int((Float(progress) * 100).rounded()))%"
}
