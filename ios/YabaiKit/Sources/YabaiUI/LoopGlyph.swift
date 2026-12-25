import SwiftUI

/// Named prototype glyphs and semantic app icons share a 24-unit viewBox.
package struct LoopGlyph: View {
    private let definition: AppIconDefinition
    private let size: CGFloat
    private static var cache: [String: Path] = [:]

    package init(_ name: String, size: CGFloat = 20, stroke: CGFloat = 1.75, filled: Bool = false) {
        let data = LoopPaths.data[name] ?? ""
        self.init(.init(data: data, stroke: stroke, fill: filled ? data : nil), size: size)
    }

    init(_ definition: AppIconDefinition, size: CGFloat) {
        self.definition = definition
        self.size = size
    }

    private static func path(_ data: String) -> Path {
        if let cached = cache[data] { return cached }
        let parsed = (try? SVGPathParser.parse(data)) ?? Path()
        cache[data] = parsed
        return parsed
    }

    package var body: some View {
        let scale = size / 24
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        ZStack {
            if let fill = definition.fill {
                Self.path(fill).applying(transform).fill(.foreground)
            }
            Self.path(definition.data).applying(transform)
                .stroke(.foreground, style: StrokeStyle(lineWidth: definition.stroke * scale, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
