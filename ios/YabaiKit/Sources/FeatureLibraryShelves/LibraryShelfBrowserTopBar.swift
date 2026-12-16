import CoreModel
import Observation
import SwiftUI
import YabaiUI

public struct LibraryShelfBrowserSearchSavedState: Codable, Equatable, Sendable {
  public var query: String
  public init(query: String = "") { self.query = query }
}
/// One query per open browser, retained across tabs. The tab bar's search writes this owner.
@MainActor @Observable public final class LibraryShelfBrowserSearchState {
  public private(set) var saved: LibraryShelfBrowserSearchSavedState
  public private(set) var context: String
  public private(set) var isOpen: Bool
  @ObservationIgnored var onChanged: (String) -> Void = { _ in }
  public init(context: String, isOpen: Bool = true, saved: LibraryShelfBrowserSearchSavedState = .init()) {
    self.context = context; self.isOpen = isOpen; self.saved = saved
  }
  public var query: String { saved.query }
  public var placeholder: String { "Search shelves" }
  public var consumesBack: Bool { !trimmed(query).isEmpty }
  public func setQuery(_ value: String) {
    guard !textEquals(saved.query, value) else { return }; saved.query = value; onChanged(value)
  }
  public func update(context: String, isOpen: Bool) {
    if !textEquals(self.context, context) || self.isOpen != isOpen { setQuery("") }
    self.context = context; self.isOpen = isOpen
  }
}

/// The host supplies the enclosing NavigationStack, so this is a bar modifier, not another route.
public struct LibraryShelfBrowserTopBar: ViewModifier {
  let state: LibraryShelfItemsBrowserState
  public init(state: LibraryShelfItemsBrowserState) { self.state = state }
  public func body(content: Content) -> some View {
    content.appTopBar(title: "Reading shelves", surfaceVisible: state.viewState.scrolled) {
      // A query consumes Back before the host leaves. With no query the native Back remains.
      if state.search.consumesBack { AppIconButton(.ArrowBack, label: "Back", action: state.back) }
    } actions: { LibraryShelfBrowserOptionsButton(state: state) }
    .modifier(ShelfSearchBackOverride(state: state))
  }
}
private struct ShelfSearchBackOverride: ViewModifier {
  let state: LibraryShelfItemsBrowserState
  func body(content: Content) -> some View {
    #if os(iOS)
    content.navigationBarBackButtonHidden(state.search.consumesBack)
      .appInternalBackAction(enabled: state.search.consumesBack, action: state.back)
    #else
    content
    #endif
  }
}
