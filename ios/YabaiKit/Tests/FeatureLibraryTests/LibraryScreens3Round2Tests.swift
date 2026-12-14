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

  private func page(timeLeftMillis: Int64? = nil) -> LibrarySeriesPageState {
    let issue = ReadableItem(id: "kavita:item:2", sourceType: .KAVITA, libraryId: "lib",
      title: "Second issue", format: .CBZ, comicMetadata: .init(series: "Neon Ronin", issueNumber: "2"))
    let series = ReadableItem(id: "kavita:series:42", sourceType: .KAVITA, libraryId: "lib",
      title: "Neon Ronin", format: .CBZ, issueCount: 2)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "series", items: [issue])
    input.actionContext = .init(progressByItemId: [issue.id: .init(label: "", fraction: 0.4)])
    return .init(series: series, issues: [issue], screen: .init(input: input), timeLeftMillis: timeLeftMillis)
  }

  // Inspect the card actually composed by the page; testing the standalone card would miss forwarding bugs.
  private func seriesCard(in value: Any, depth: Int = 0) -> LibrarySeriesReadingCard? {
    if let card = value as? LibrarySeriesReadingCard { return card }
    guard depth < 12 else { return nil }
    for child in Mirror(reflecting: value).children {
      if let card = seriesCard(in: child.value, depth: depth + 1) { return card }
    }
    return nil
  }
  private func barLabel(_ state: LibrarySeriesPageState) throws -> String {
    let card = try #require(seriesCard(in: LibrarySeriesPageTopContent(state: state).body))
    return try #require(card.body as? LibraryReadingCard).barLabel
  }

  @Test func seriesPageForwardsCurrentIssueReadingTimeEstimate() throws {
    let state = page(timeLeftMillis: 25 * 60 * 1000)
    #expect(try barLabel(state) == "40% · 25 min left")
    state.timeLeftMillis = nil
    #expect(try barLabel(state) == "40%")
    #expect(try barLabel(page()) == "40%")
    state.update(series: state.series, issues: state.issues, input: state.screen.input, timeLeftMillis: 10 * 60 * 1000)
    #expect(try barLabel(state) == "40% · 10 min left")
    state.update(series: state.series, issues: state.issues, input: state.screen.input)
    #expect(try barLabel(state) == "40%")
  }

  @Test func activeSeriesSearchHidesHeaderAndKeepsNavigationName() {
    let state = page()
    let screen = state.screen
    screen.reportViewport(position: .init(), visible: [0], scrolling: false, headerTitleVisible: true)
    #expect(screen.input.header?.title == "Neon Ronin" && state.navigationTitle == nil)
    var input = screen.input
    input.searchQuery = "second"
    state.update(series: state.series, issues: state.issues, input: input)
    #expect(screen.input.header == nil)
    #expect(state.navigationTitle == "Neon Ronin")
    input.searchQuery = ""
    state.update(series: state.series, issues: state.issues, input: input)
    screen.reportViewport(position: .init(), visible: [0], scrolling: false, headerTitleVisible: true)
    #expect(screen.input.header?.title == "Neon Ronin")
    #expect(screen.input.header?.summary == "1 issue · 1 in progress")
    #expect(state.navigationTitle == nil)
    screen.reportViewport(position: .init(index: 2, offset: 0), visible: [2], scrolling: false, headerTitleVisible: false)
    #expect(state.navigationTitle == "Neon Ronin")
    input.searchQuery = " \n\t"
    state.update(series: state.series, issues: state.issues, input: input)
    #expect(screen.input.header?.title == "Neon Ronin")
  }
}
