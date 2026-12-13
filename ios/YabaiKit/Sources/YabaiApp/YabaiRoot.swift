import FeatureLibrary
import FeatureSettings
import SwiftUI
import YabaiUI

@MainActor @Observable final class AppBootstrap {
  static let shared = AppBootstrap()
  private(set) var graph: YabaiAppGraph?
  private(set) var ready = false
  private(set) var failed = false
  @ObservationIgnored private var startup: Task<Void, Never>?

  var theme: ThemeMode {
    guard let graph else { return .system }
    return ready ? graph.owner.routeState.themeMode : graph.startupTheme
  }

  // The process owns the startup task. A disappearing scene may stop awaiting
  // it without cancelling the other scene's graph or starting another one.
  func load(
    build: @escaping @MainActor () async throws -> YabaiAppGraph = {
      var config = YabaiAppConfiguration()
      config.syntheticLibraryCount = SyntheticLibrarySeeder.count(in: ProcessInfo.processInfo.arguments)
      config.syntheticStartOnKavita = ProcessInfo.processInfo.arguments.contains("-YabaiSeedStartOnKavita")
      return try await YabaiAppGraph(configuration: config)
    },
    start: @escaping @MainActor (YabaiAppGraph) async throws -> Void = { try await $0.start() }
  ) async {
    if let startup { return await startup.value }
    let task = Task { @MainActor in
      do {
        let graph = try await build()
        self.graph = graph
        try await start(graph)
        ready = true
      } catch {
        graph?.cancel()
        failed = true
      }
    }
    startup = task
    await task.value
  }
}

public struct YabaiRoot: View {
  private let bootstrap = AppBootstrap.shared
  @State private var screenIsDark: Bool?
  public init() {}

  public var body: some View {
    Group {
      if bootstrap.failed {
        AppEmptyState("Couldn’t open yabai", body: "Close the app and try again.")
      } else if bootstrap.ready, let graph = bootstrap.graph {
        UnifiedReaderRoute(graph: graph)
          .environment(\.appToastState, graph.toasts)
          .environment(\.libraryBookDescriptionLoader, graph.stores.descriptions)
          #if os(iOS)
            .environment(\.systemAppearanceIsDark, screenIsDark)
            .background { ScreenAppearance(dark: $screenIsDark) }
          #endif
          .yabaiAppServices(graph)
      } else {
        AppBackground { Rectangle().opacity(.zero) }
      }
    }
    .unifiedReaderTheme(bootstrap.theme)
    .task { await bootstrap.load() }
  }
}
