import CoreModel
import Foundation
import SwiftUI
import Testing
@testable import FeatureLibrary

@MainActor struct LibraryScreens3Round2Tests {
  @Test func bookTypographyUsesTokenOrNamedBookPageStyle() throws {
    let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent("Sources/FeatureLibrary")
    let expandable = try String(contentsOf: sources.appendingPathComponent("LibraryExpandableText.swift"), encoding: .utf8)
    let book = try String(contentsOf: sources.appendingPathComponent("LibraryBookPage+Views.swift"), encoding: .utf8)
    #expect(!expandable.contains(".adjusted("))
    let viewStart = try #require(book.range(of: "public struct LibraryBookPageTop: View {"))
    let bookViews = book[viewStart.lowerBound...]
    #expect(!bookViews.contains(".adjusted("))
    #expect(bookViews.contains("LibraryBookPageMetrics.titleStyle"))
  }

}
