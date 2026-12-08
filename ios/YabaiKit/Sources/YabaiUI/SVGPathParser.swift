import SwiftUI

public struct AppIconDefinition: Sendable {
    public struct Part: Sendable {
        public let translateX: CGFloat
        public let translateY: CGFloat
        public let evenOdd: Bool
        public let data: String
    }
    public let name: String
    public let width: CGFloat
    public let height: CGFloat
    public let parts: [Part]
}

/// SVG path grammar, including implicit repetitions, reflected controls and elliptical arcs.
/// Parsing is independent of view layout. Malformed input throws rather than truncating an icon.
public enum SVGPathParser {
    public enum ParseError: Error, Equatable { case invalidToken, missingCommand, missingArguments, invalidArc }
    private enum Token { case command(Character), number(Double) }

    public static func parse(_ source: String) throws -> Path {
        let tokens = try tokenize(source)
        var index = 0
        var command: Character?
        var previous: Character?
        var point = CGPoint.zero
        var start = CGPoint.zero
        var cubic: CGPoint?
        var quadratic: CGPoint?
        var path = Path()
        func numbers(_ count: Int) throws -> [Double] {
            guard tokens.count - index >= count else { throw ParseError.missingArguments }
            var values: [Double] = []
            for _ in 0..<count {
                guard case let .number(n) = tokens[index] else { throw ParseError.missingArguments }
                values.append(n)
                index += 1
            }
            return values
        }
        while index < tokens.count {
            if case let .command(c) = tokens[index] { command = c; index += 1 }
            guard let c = command else { throw ParseError.missingCommand }
            let upper = Character(c.uppercased())
            let relative = c.isLowercase
            let origin = relative ? point : .zero
            func xy(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: origin.x + x, y: origin.y + y) }
            var nextCubic: CGPoint?
            var nextQuadratic: CGPoint?
            switch upper {
            case "M", "L", "T":
                let a = try numbers(2); let end = xy(a[0], a[1])
                if upper == "M" {
                    path.move(to: end); start = end; command = relative ? "l" : "L"
                } else if upper == "T" {
                    let control = (previous == "Q" || previous == "T") ? reflect(quadratic ?? point, around: point) : point
                    path.addQuadCurve(to: end, control: control); nextQuadratic = control
                } else { path.addLine(to: end) }
                point = end
            case "H":
                let a = try numbers(1); point.x = origin.x + a[0]; path.addLine(to: point)
            case "V":
                let a = try numbers(1); point.y = origin.y + a[0]; path.addLine(to: point)
            case "C":
                let a = try numbers(6)
                let c1 = xy(a[0], a[1]), c2 = xy(a[2], a[3]), end = xy(a[4], a[5])
                path.addCurve(to: end, control1: c1, control2: c2); point = end; nextCubic = c2
            case "S":
                let a = try numbers(4)
                let c1 = (previous == "C" || previous == "S") ? reflect(cubic ?? point, around: point) : point
                let c2 = xy(a[0], a[1]), end = xy(a[2], a[3])
                path.addCurve(to: end, control1: c1, control2: c2); point = end; nextCubic = c2
            case "Q":
                let a = try numbers(4); let control = xy(a[0], a[1]), end = xy(a[2], a[3])
                path.addQuadCurve(to: end, control: control); point = end; nextQuadratic = control
            case "A":
                let a = try numbers(7)
                guard (a[3] == 0 || a[3] == 1), (a[4] == 0 || a[4] == 1) else { throw ParseError.invalidArc }
                let end = xy(a[5], a[6])
                arc(&path, from: point, to: end, rx: a[0], ry: a[1], rotation: a[2], large: a[3] == 1, sweep: a[4] == 1)
                point = end
            case "Z":
                path.closeSubpath(); point = start; command = nil
            default: throw ParseError.invalidToken
            }
            previous = upper; cubic = nextCubic; quadratic = nextQuadratic
        }
        return path
    }

    private static func reflect(_ control: CGPoint, around point: CGPoint) -> CGPoint {
        CGPoint(x: 2 * point.x - control.x, y: 2 * point.y - control.y)
    }

    private static func tokenize(_ source: String) throws -> [Token] {
        let scanner = Scanner(string: source)
        scanner.locale = Locale(identifier: "en_US_POSIX")
        scanner.charactersToBeSkipped = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ","))
        var result: [Token] = []
        let commands = CharacterSet(charactersIn: "MmLlHhVvCcSsQqTtAaZz")
        var arcArgument: Int?
        while !scanner.isAtEnd {
            if let text = scanner.scanCharacters(from: commands) {
                result += text.map { .command($0) }
                arcArgument = text.last.map { $0 == "a" || $0 == "A" } == true ? 0 : nil
            } else if arcArgument == 3 || arcArgument == 4 {
                // Flags are exactly one character: 01-10 means 0, 1, -10.
                if scanner.scanString("0") != nil { result.append(.number(0)) }
                else if scanner.scanString("1") != nil { result.append(.number(1)) }
                else { throw ParseError.invalidArc }
                arcArgument = (arcArgument ?? 0) + 1
            } else if let value = scanner.scanDouble(), value.isFinite {
                result.append(.number(value))
                if let argument = arcArgument { arcArgument = (argument + 1) % 7 }
            } else { throw ParseError.invalidToken }
        }
        return result
    }

    /// W3C endpoint-to-centre conversion; split into at most quarter-circle cubics.
    private static func arc(_ path: inout Path, from p: CGPoint, to q: CGPoint,
                            rx: Double, ry: Double, rotation: Double, large: Bool, sweep: Bool) {
        guard p != q else { return }
        var rx = abs(rx), ry = abs(ry)
        guard rx > 0, ry > 0 else { path.addLine(to: q); return }
        let phi = rotation * .pi / 180, co = cos(phi), si = sin(phi)
        let dx = (p.x - q.x) / 2, dy = (p.y - q.y) / 2
        let x = co * dx + si * dy, y = -si * dx + co * dy
        let lambda = x * x / (rx * rx) + y * y / (ry * ry)
        if lambda > 1 { let scale = sqrt(lambda); rx *= scale; ry *= scale }
        let denominator = rx * rx * y * y + ry * ry * x * x
        let numerator = rx * rx * ry * ry - denominator
        let factor = (large == sweep ? -1.0 : 1.0) * sqrt(max(0, numerator / denominator))
        let cxp = factor * rx * y / ry, cyp = -factor * ry * x / rx
        let cx = co * cxp - si * cyp + (p.x + q.x) / 2
        let cy = si * cxp + co * cyp + (p.y + q.y) / 2
        let begin = atan2((y - cyp) / ry, (x - cxp) / rx)
        var delta = atan2((-y - cyp) / ry, (-x - cxp) / rx) - begin
        if sweep && delta < 0 { delta += 2 * .pi }
        if !sweep && delta > 0 { delta -= 2 * .pi }
        let segments = max(1, Int(ceil(abs(delta) / (.pi / 2))))
        let step = delta / Double(segments)
        func map(_ u: Double, _ v: Double) -> CGPoint {
            CGPoint(x: cx + rx * co * u - ry * si * v, y: cy + rx * si * u + ry * co * v)
        }
        for i in 0..<segments {
            let a = begin + Double(i) * step, b = a + step
            let k = 4 / 3.0 * tan((b - a) / 4)
            path.addCurve(to: i == segments - 1 ? q : map(cos(b), sin(b)),
                          control1: map(cos(a) - k * sin(a), sin(a) + k * cos(a)),
                          control2: map(cos(b) + k * sin(b), sin(b) - k * cos(b)))
        }
    }
}
