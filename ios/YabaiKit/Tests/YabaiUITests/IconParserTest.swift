import SwiftUI
import Testing
@testable import YabaiUI

struct IconParserTest {
    @Test func everyBundledIconParsesAndFitsItsViewport() throws {
        #expect(AppIcons.allCases.count == 61)
        for icon in AppIcons.allCases {
            let definition = icon.definition
            for part in definition.parts {
                let path = try SVGPathParser.parse(part.data).applying(CGAffineTransform(translationX: part.translateX, y: part.translateY))
                let bounds = path.boundingRect
                #expect(!path.isEmpty, "\(icon)")
                #expect(bounds.minX >= -0.01 && bounds.minY >= -0.01, "\(icon): \(bounds)")
                #expect(bounds.maxX <= definition.width + 0.01 && bounds.maxY <= definition.height + 0.01, "\(icon): \(bounds)")
            }
        }
    }
    @Test func addIconMatchesHandComputedCross() throws {
        // ic_add.xml starts at (440,-440); translateY=960 makes (440,520).
        // Arms run between 200 and 760, thickness 80; the hollow corners are outside.
        let part = try #require(AppIcons.Add.definition.parts.first)
        let path = try SVGPathParser.parse(part.data).applying(CGAffineTransform(translationX: part.translateX, y: part.translateY))
        #expect(path.contains(CGPoint(x: 480, y: 480)))
        #expect(path.contains(CGPoint(x: 240, y: 480)))
        #expect(path.contains(CGPoint(x: 480, y: 240)))
        #expect(!path.contains(CGPoint(x: 240, y: 240)))
        #expect(path.boundingRect == CGRect(x: 200, y: 200, width: 560, height: 560))
    }
    @Test func absoluteAndRelativeCommandsAgree() throws {
        let a = try SVGPathParser.parse("M10 10 L20 10 H30 V20 C30 25 25 30 20 30 S10 25 10 20 Q5 15 10 10 T20 10 Z")
        let b = try SVGPathParser.parse("m10 10 l10 0 h10 v10 c0 5 -5 10 -10 10 s-10 -5 -10 -10 q-5 -5 0 -10 t10 0 z")
        #expect(a == b)
    }
    @Test func repeatedArgumentsAndExponents() throws {
        #expect(try SVGPathParser.parse("M1e1,10 20,10 20,20z") == SVGPathParser.parse("M10 10L20 10L20 20Z"))
    }
    @Test func quarterCircleArcHasKnownControls() throws {
        let path = try SVGPathParser.parse("M10 0 A10 10 0 0 1 0 10")
        var curves: [(CGPoint, CGPoint, CGPoint)] = []
        path.forEach { if case let .curve(to, control1, control2) = $0 { curves.append((to, control1, control2)) } }
        let curve = try #require(curves.first)
        #expect(curves.count == 1)
        #expect(curve.0 == CGPoint(x: 0, y: 10))
        #expect(abs(curve.1.x - 10) < 0.00001)
        #expect(abs(curve.1.y - 5.522847498) < 0.00001)
        #expect(abs(curve.2.x - 5.522847498) < 0.00001)
        #expect(abs(curve.2.y - 10) < 0.00001)
        #expect(try SVGPathParser.parse("M10 0 a10 10 0 0 1 -10 10") == path)
    }
    @Test func arcFlagsRotationAndDegeneracy() throws {
        for large in [0, 1] { for sweep in [0, 1] {
            let path = try SVGPathParser.parse("M0 0 A20 10 45 \(large) \(sweep) 30 20")
            #expect(path.currentPoint == CGPoint(x: 30, y: 20))
            #expect(path.boundingRect.width.isFinite)
        } }
        #expect(try SVGPathParser.parse("M0 0 A0 10 0 0 1 10 10") == SVGPathParser.parse("M0 0 L10 10"))
        #expect(try SVGPathParser.parse("M0 0 A10 10 0 0 1 0 0") == SVGPathParser.parse("M0 0"))
    }
    @Test func compactArcFlagsAreSingleCharacters() throws {
        let separated = try SVGPathParser.parse("M10 0 a10 10 0 0 1 -10 10")
        #expect(try SVGPathParser.parse("M10 0 a10 10 0 01-10 10") == separated)
        for large in [0, 1] { for sweep in [0, 1] {
            #expect(try SVGPathParser.parse("M0 0 A20 10 45 \(large)\(sweep)30 20") ==
                        SVGPathParser.parse("M0 0 A20 10 45 \(large) \(sweep) 30 20"))
        } }
        #expect(try SVGPathParser.parse("M10 0 a10 10 0 01-10 10 10 10 0 0110-10") ==
                    SVGPathParser.parse("M10 0 a10 10 0 0 1 -10 10 10 10 0 0 1 10 -10"))
        for flags in ["2 0", "0 2", "-1 0", "+1 0", "0.0 1", "1.0 0"] {
            #expect(throws: (any Error).self) { try SVGPathParser.parse("M0 0 A10 10 0 \(flags) 10 10") }
        }
    }
    @Test func malformedPathsThrow() {
        for source in ["1 2", "M", "M1", "M0 0 L", "M0 0 X1 2", "M0 0 A1 1 0 2 0 3 3", "M0 0Z1 2"] {
            #expect(throws: (any Error).self) { try SVGPathParser.parse(source) }
        }
    }
}
