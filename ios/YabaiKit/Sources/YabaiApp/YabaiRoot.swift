import CoreModel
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
  /// The theme of the last run, for the moment before the stores are open.
  private let savedTheme: ThemeMode

  init(savedTheme: ThemeMode = loadStartupSettingsPreferences().themeMode) {
    self.savedTheme = savedTheme
  }

  var theme: ThemeMode {
    guard let graph else { return savedTheme }
    return ready ? graph.owner.routeState.themeMode : graph.startupTheme
  }

  // The process owns the startup task. A disappearing scene may stop awaiting
  // it without cancelling the other scene's graph or starting another one.
  func load(
    retry: Bool = false,
    build: @escaping @MainActor () async throws -> YabaiAppGraph = {
      var config = YabaiAppConfiguration()
      #if DEBUG && targetEnvironment(simulator)
        config.configureOfflineWalkthrough()
        OfflineTranslationFixture.install(in: &config)
        if let id = SyntheticLibrarySeeder.journalFixture {
          let folder = "LoopJournal-" + id.uuidString
          config.applicationSupport.appendPathComponent(folder)
          config.documents.appendPathComponent(folder)
          config.caches.appendPathComponent(folder)
          config.suiteName = { folder + "." + $0 }
        }
        if SyntheticLibrarySeeder.usesViewFixtures {
          // Keep the walk independent of any previous synthetic catalogue on this simulator.
          let id = ProcessInfo.processInfo.environment["YABAI_VIEWS_ID"].flatMap(UUID.init(uuidString:))
          let folder = "LoopViews-" + (id?.uuidString ?? "default")
          config.applicationSupport.appendPathComponent(folder)
          config.documents.appendPathComponent(folder)
          config.caches.appendPathComponent(folder)
          config.suiteName = { folder + "." + $0 }
        } else if SyntheticLibrarySeeder.usesFacetFixtures {
          // Give the remote test catalog its own database and preferences.
          // Switching fixtures must not replace the Local walkthrough books.
          config.applicationSupport.appendPathComponent("LoopFacets")
          config.documents.appendPathComponent("LoopFacets")
          config.caches.appendPathComponent("LoopFacets")
          config.suiteName = { "LoopFacets." + $0 }
        }
      #endif
      config.syntheticLibraryCount = SyntheticLibrarySeeder.count(in: ProcessInfo.processInfo.arguments)
      config.syntheticStartOnKavita = ProcessInfo.processInfo.arguments.contains("-YabaiSeedStartOnKavita")
      return try await YabaiAppGraph(configuration: config)
    },
    start: @escaping @MainActor (YabaiAppGraph) async throws -> Void = { try await $0.start() }
  ) async {
    if retry && failed {
      failed = false
      startup = nil
    }
    if let startup { return await startup.value }
    let task = Task { @MainActor in
      do {
        let graph = try await build()
        self.graph = graph
        try await start(graph)
        ready = true
      } catch {
        graph?.cancel()
        graph = nil
        failed = true
      }
    }
    startup = task
    await task.value
  }
}

public struct YabaiRoot: View {
  private let bootstrap = AppBootstrap.shared
  @Environment(\.scenePhase) private var phase
  @State private var screenIsDark: Bool?
  public init() {}

  /// Comics and PDFs lie on a near-black canvas in every theme, so the clock above them is light.
  private var comicOpen: Bool {
    guard let route = bootstrap.graph?.owner.routeState, route.isReading else { return false }
    return route.activeReader == .PDF || route.activeReader?.isComicReaderFormat() == true
  }

  public var body: some View {
    #if DEBUG
      if let gallery = LoopPileGallery(arguments: ProcessInfo.processInfo.arguments) {
        gallery
      } else {
        application
      }
    #else
      application
    #endif
  }

  private var application: some View {
    Group {
      if bootstrap.failed {
        AppEmptyState("Couldn’t open yabai", body: "Your library couldn’t be opened.",
          actions: { AppButton("Try again") { Task { await bootstrap.load(retry: true) } } })
      } else if bootstrap.ready, let graph = bootstrap.graph {
        UnifiedReaderRoute(graph: graph)
          .environment(\.appToastState, graph.toasts)
          .environment(\.libraryBookDescriptionLoader, graph.stores.descriptions)
          #if os(iOS)
            .environment(\.systemAppearanceIsDark, screenIsDark)
            .background { ScreenAppearance(dark: $screenIsDark, windowIsDark: comicOpen) }
          #endif
          .yabaiAppServices(graph)
      } else {
        AppBackground { Rectangle().opacity(.zero) }
      }
    }
    .modifier(AppSheetBackdropHost(bookOpen: bootstrap.graph?.owner.routeState.isReading == true))
    .unifiedReaderTheme(bootstrap.theme, comicOpen: comicOpen, deviceIsDark: screenIsDark)
    .task { await bootstrap.load() }
    .onLatest(of: phase) { _, current in
      if current == .active && bootstrap.failed {
        Task { await bootstrap.load(retry: true) }
      }
    }
  }
}
