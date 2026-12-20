import SwiftUI

/// The stroke is expressed in the prototype's 24-unit viewBox, including when
/// the same path appears at a different size in a sheet or on a cover.
package struct LoopGlyph: View {
    private let name: String
    private let size: CGFloat
    private let stroke: CGFloat
    private let filled: Bool
    private static var cache: [String: Path] = [:]

    package init(_ name: String, size: CGFloat = 20, stroke: CGFloat = 1.75, filled: Bool = false) {
        self.name = name
        self.size = size
        self.stroke = stroke
        self.filled = filled
    }

    private var path: Path {
        if let cached = Self.cache[name] { return cached }
        guard let source = LoopPaths.data[name], let parsed = try? SVGPathParser.parse(source) else {
            assertionFailure("Unknown or invalid Loop glyph \(name)")
            return Path()
        }
        Self.cache[name] = parsed
        return parsed
    }

    package var body: some View {
        let scale = size / 24
        let shape = path.applying(CGAffineTransform(scaleX: scale, y: scale))
        ZStack {
            if filled { shape.fill(.foreground) }
            shape.stroke(.foreground, style: StrokeStyle(lineWidth: stroke * scale, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
