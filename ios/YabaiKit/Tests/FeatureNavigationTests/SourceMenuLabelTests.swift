import CoreModel
import SwiftUI
import Testing

@testable import FeatureNavigation

@MainActor struct SourceMenuLabelTests {
  @Test func librarySourceCanShortenWithoutWrappingAtLargeType() throws {
    for size in [DynamicTypeSize.large, .accessibility2] {
      let button = SourceNavigationMenu(sourceOrder: SourceType.allCases, currentSource: .GRIMMORY,
                                        allowsCompression: true) { _ in }
      let renderer = ImageRenderer(content: button.dynamicTypeSize(size))
      let ideal = try #require(renderer.cgImage)
      renderer.proposedSize = .init(width: 92, height: nil)
      let compact = try #require(renderer.cgImage)
      #expect(compact.width <= 92)
      #expect(compact.width < ideal.width)
      #expect(compact.height == ideal.height)
    }
  }

  @Test func narrowToolbarKeepsTheWholeSourceLabel() throws {
    for source in SourceType.allCases {
      let button = SourceNavigationMenu(sourceOrder: SourceType.allCases, currentSource: source) {
        _ in
      }
      let renderer = ImageRenderer(content: button)
      let ideal = try #require(renderer.cgImage)
      renderer.proposedSize = .init(width: 92, height: nil)
      let compact = try #require(renderer.cgImage)
      #expect(compact.width == ideal.width, "\(source)")
      #expect(compact.height == ideal.height)
    }
  }
}
