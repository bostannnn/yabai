import CoreModel
import Observation
import SwiftUI
import YabaiUI

private struct LibraryBookDescriptionLoaderKey: EnvironmentKey {
  static let defaultValue: (any LibraryBookDescriptionLoader)? = nil
}
extension EnvironmentValues {
  public var libraryBookDescriptionLoader: (any LibraryBookDescriptionLoader)? {
    get { self[LibraryBookDescriptionLoaderKey.self] }
    set { self[LibraryBookDescriptionLoaderKey.self] = newValue }
  }
}

@MainActor @Observable public final class LibraryBookDescriptionOwner {
  public private(set) var text: String?
  public private(set) var loading = false
  @ObservationIgnored private var pass = 0
  @ObservationIgnored private var loadedText: String?
  @ObservationIgnored private var catalogText: String?
  public init(item: ReadableItem) { text = item.description; catalogText = item.description }
  public func reset(item: ReadableItem) {
    pass += 1; loadedText = nil; catalogText = item.description; text = item.description; loading = false
  }
  public func updateCatalog(item: ReadableItem) {
    catalogText = item.description; text = loadedText ?? catalogText
    if nonblank(catalogText) != nil { loading = false }
  }
  public func load(item: ReadableItem, loader: (any LibraryBookDescriptionLoader)?,
                   sleep: @escaping LibraryScreenSleep = libraryScreenSleep) async throws {
    reset(item: item)
    guard let loader else { return }
    let ticket = pass
    defer { if ticket == pass { loading = false } }
    enum Event: Sendable { case slow, loaded(String?) }
    try await withThrowingTaskGroup(of: Event.self) { group in
      group.addTask { try await sleep(BookDescriptionPlaceholderDelayMillis); return .slow }
      group.addTask { .loaded(try await loader.description(item)) }
      do {
        while let event = try await group.next() {
          try Task.checkCancellation()
          guard ticket == pass else { group.cancelAll(); return }
          switch event {
          case .slow: loading = nonblank(catalogText) == nil
          case .loaded(let value):
            loadedText = value; text = value ?? catalogText; loading = false
            group.cancelAll(); return
          }
        }
      } catch {
        group.cancelAll()
        throw error
      }
    }
    try Task.checkCancellation()
  }
}

struct LibraryBookDescriptionPlaceholder: View {
  @Environment(\.appTheme) private var theme
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      ForEach(Array([1.0, 0.96, 0.58].enumerated()), id: \.offset) { _, fraction in
        GeometryReader { proxy in
          RoundedRectangle(cornerRadius: AppLayout.countGap).fill(theme.colors[.surfaceRaised].color).frame(width: proxy.size.width * fraction)
        }.frame(height: AppLayout.controlInset)
      }
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.controlInset)
      .appSkeletonPulse()
  }
}
