#if os(macOS)
import Foundation
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct SharedListLookTests {
  private func render(_ view: some View, theme: AppTheme = DesignTokens.paper) throws -> CGImage {
    let renderer = ImageRenderer(content: view.frame(width: 360).appTheme(theme)
      .environment(\._accessibilityReduceMotion, true))
    renderer.colorMode = .nonLinear
    return try #require(renderer.cgImage)
  }

  // Sample the leading padding, midway down the row and clear of the rounded corners.
  private func backgroundPixel(_ image: CGImage) throws -> Color {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    var bytes = [UInt8](repeating: 0, count: 4)
    try bytes.withUnsafeMutableBytes { data in
      let context = try #require(CGContext(data: data.baseAddress, width: 1, height: 1,
        bitsPerComponent: 8, bytesPerRow: 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.draw(image, in: CGRect(x: -2, y: -image.height / 2, width: image.width, height: image.height))
    }
    #expect(bytes[3] == 255)
    return Color(.sRGB, red: Double(bytes[0]) / 255, green: Double(bytes[1]) / 255, blue: Double(bytes[2]) / 255)
  }

  @Test func selectedMetadataOnRealPanelSegments() throws {
    for theme in DesignTokens.themes {
      var env = EnvironmentValues()
      env.appTheme = theme
      let colors = env.loopColors
      func luminance(_ color: Color) -> Float {
        let c = color.resolve(in: env)
        return 0.2126 * c.linearRed + 0.7152 * c.linearGreen + 0.0722 * c.linearBlue
      }
      let row = AppListRow("Classics", line: "12 books", onClick: {}, selected: true, cover: { Color.clear })
      let reference = try backgroundPixel(render(row.background(colors.soft), theme: theme))
      for (top, bottom) in [(true, false), (false, false), (false, true), (true, true)] {
        let image = try render(row.modifier(ListsPanelSegment(top: top, bottom: bottom)), theme: theme)
        let actual = try backgroundPixel(image)
        #expect(actual == reference)
        let a = luminance(colors.mutedOnWash) + 0.05, b = luminance(actual) + 0.05
        #expect(max(a, b) / min(a, b) >= 4.5, "Selected metadata in \(theme.id)")
      }
    }
  }

  @Test func authorRuleUsesFieldIconAndSuppliedInset() throws {
    let rule = ListRule(field: .Author, operator: .AnyOf, values: ["Le Guin"])
    let state = try SmartListEditorState(draft: .init(name: "Books", rules: ListRules(rules: [rule])),
      items: [], progressByItemId: [:], onDevice: [], servers: [], canDelete: false, onDraftChange: { _ in })
    let panel = SmartListRulesPanel(state: state)
    for (group, inset) in [(nil as Int?, CGFloat(20)), (0, CGFloat(58))] {
      let row = panel.ruleRow(rule, slot: RuleSlot(group: group, index: 0), inset: inset)
      let reference = AppSettingsRow(rule.field.label, supporting: state.ruleLine(rule), icon: .Author,
        onClick: {}, showChevron: false, horizontalInset: inset,
        trailing: { AppIconButton(.Close, label: "Remove the Author rule") {} })
      let actual = try #require(render(row).dataProvider?.data)
      let expected = try #require(render(reference).dataProvider?.data)
      #expect(CFEqual(actual, expected))
    }
  }
}
#endif
