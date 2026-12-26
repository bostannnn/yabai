import SwiftUI

/// Ranges are UTF-16 offsets, shared with the library search model.
public struct AppMarkedText: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTypeScale) private var scale
    let text: String
    let ranges: [Range<Int>]
    let highlighted: Bool
    public init(_ text: String, ranges: [Range<Int>], highlighted: Bool = false) {
        self.text = text; self.ranges = ranges; self.highlighted = highlighted
    }
    public var body: some View {
        var attributed = AttributedString(text)
        for range in ranges where range.lowerBound >= 0 && range.upperBound <= text.utf16.count && !range.isEmpty {
            let nsRange = NSRange(location: range.lowerBound, length: range.count)
            if let stringRange = Range(nsRange, in: text), let converted = Range(stringRange, in: attributed) {
                attributed[converted].font = LoopType.scaled(DesignTokens.Typography.bodyMedium.adjusted(weight: AppWeight.strong), by: scale).font
                if highlighted {
                    attributed[converted].backgroundColor = loop.wash
                    attributed[converted].foregroundColor = loop.onWash
                }
            }
        }
        return Text(attributed).appTextStyle(DesignTokens.Typography.bodyMedium)
    }
}
