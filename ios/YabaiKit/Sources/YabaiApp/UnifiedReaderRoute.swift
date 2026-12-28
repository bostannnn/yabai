import AppCore
import CoreModel
import FeatureLibrary
import FeatureNavigation
import FeatureSettings
import SwiftUI
import YabaiUI

#if os(iOS)
  import UIKit
#endif

extension AppUiState {
  var isReading: Bool { activeReader != nil && hasSelectedItem }

  func refreshSource(active: Bool, downloads: Bool) -> SourceType? {
    guard active, !isReading, topLevel == .Library, !downloads, readerCompletionState == nil,
      remoteConnection(selectedSource)?.hasStoredSession == true
    else { return nil }
    return selectedSource
  }
}

extension AppViewModel {
  func libraryRefreshSource(active: Bool) -> SourceType? {
    guard remoteReaderIssue == nil else { return nil }
    return routeState.refreshSource(active: active, downloads: isDownloadsSheetVisible)
  }
}

extension AnyTransition {
  static var phoneFadeThrough: AnyTransition {
    let delay = Double(AppMotion.screenFadeOutMillis) / 1000
    return .asymmetric(
      insertion: .opacity.animation(
        .easeOut(duration: Double(AppMotion.screenFadeInMillis) / 1000).delay(delay)
      )
      .combined(
        with: .scale(scale: AppMotion.fadeThroughInitialScale).animation(AppMotion.spatial)),
      removal: .opacity.animation(.linear(duration: delay)))
  }
}

struct UnifiedReaderRoute: View {
  let graph: YabaiAppGraph
  @State private var frame: PhoneFrame?
  @State private var pickedFile = LibraryImportPresentation()
  @State private var dockHeight: CGFloat = 0
  @SceneStorage("finished_review") private var savedReview: Data?
  @SceneStorage("source_start") private var savedStart: String?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var phase
  @Environment(\.appTheme) private var theme

  var body: some View {
    AppBackground {
      if let frame {
        root(frame)
      } else {
        Rectangle().opacity(.zero)
      }
    }
    .onAppear {
      if frame == nil {
        let preferences = UserDefaults(suiteName: graph.firstLaunchSuite)
        frame = PhoneFrame(graph: graph, start: SourceStartRoute(preferences: preferences, saved: savedStart))
      }
    }
    .onLatest(of: frame?.start.request) { savedStart = frame?.start.request?.saved }
  }

  private func content(_ frame: PhoneFrame) -> some View {
    let owner = graph.owner
    let ui = owner.routeState
    @Bindable var files = frame.files
    return Group {
      if let request = frame.start.request, !ui.isReading {
        SourceStartHost(frame: frame, request: request)
          .transition(reduceMotion ? .identity : .phoneFadeThrough)
      } else if frame.start.resolved || ui.isReading {
        UnifiedReaderScaffold(frame: frame)
          .transition(reduceMotion ? .identity : .phoneFadeThrough)
      } else {
        Rectangle().opacity(.zero)
      }
    }
    .animation(reduceMotion ? nil : AppMotion.effects, value: frame.start.request)
    .overlay(alignment: .bottom) {
      if let message = frame.snackbar {
        AppSnackbar(message: message, actionContentColor: theme.colors[.inversePrimary].color)
          .padding(AppLayout.gutter)
      }
    }
    .environment(\.libraryDockHeight, frame.tab == .library && !ui.isReading ? dockHeight : 0)
    .onPreferenceChange(LoopDockHeight.self) { dockHeight = $0 }
    .overlay { AppToastHost(bottomPadding: AppToastDefaults.bottomPadding + (ui.isReading ? 0 : dockHeight)) }
    .overlay {
      if let book = FinishedBook(ui: ui) {
        ReaderFinishedHost(frame: frame, book: book, saved: $savedReview)
          .id(textKey(book.item.id))
          .environment(\.libraryCoverGeneration, frame.generation)
          .environment(\.libraryCoverAsPrinted, ui.libraryCoverAsPrinted)
      }
    }
    .overlay {
      if owner.importingBook && !frame.start.importing && !pickedFile.inFlight {
        AppPanel {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            Text("Importing book…").loopText(LoopType.synopsis)
            AppProgressBar(fraction: nil)
          }.padding(AppLayout.inset)
        }.frame(maxWidth: AppLayout.menuWidth).padding(AppLayout.inset)
      }
    }
    .modifier(LibraryImportSheet(state: pickedFile, files: frame.files))
    .filesImportPicker(
      isPresented: $files.isPresented,
      onFailure: { owner.toasts.show(AppToasts.importFailed($0)) },
      onPick: { url in
        if frame.start.request != nil {
          frame.start.picked(url, owner: owner)
        } else {
          pickedFile.start(url, owner: owner, files: frame.files)
        }
      })
  }

  private func root(_ frame: PhoneFrame) -> some View {
    let owner = graph.owner
    let ui = owner.routeState
    let known = knownConnectedServers(sessions: ui.serverSessions)
    let refresh = owner.libraryRefreshSource(active: phase == .active)
    return content(frame)
    .onLatest(of: ui, initial: true) { _, value in frame.update(value, savedReview: $savedReview) }
    .onLatest(of: known, initial: true) { _, sources in
      if let sources { owner.recordConnectedSources(sources) }
    }
    .onChange(of: phase, initial: true) { _, current in
      if current == .active { owner.refreshProgress() }
      if current == .background {
        graph.applicationScope.launch { try await owner.onAppStopped() }
        // Behind other apps a large footprint gets the app closed. What was on screen last stays for the way back.
        graph.stores.coverResolver.decoded.trim(toFraction: 0.35)
      }
    }
    #if os(iOS)
      .onReceive(
        NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)
      ) { _ in
        graph.stores.coverResolver.decoded.trim(toFraction: 0.2)
        frame.releaseIdleSearch()
        graph.applicationScope.launch { try await owner.onTrimMemory(.memoryWarning) }
      }
      .onLatest(of: ui.isReading, initial: true) { _, reading in
        YabaiOrientationDelegate.readerChanged(reading)
      }
    #endif
    .task(latest: refresh) {
      guard refresh != nil else { return }
      do {
        try await Task.sleep(for: .seconds(2))
        try Task.checkCancellation()
        guard owner.libraryRefreshSource(active: phase == .active) == refresh else { return }
        owner.onLibraryShown()
      } catch { frame.showFailure(error) }
    }
    .task {
      do {
        for try await times in graph.stores.preferences.syncTimes.syncTimes {
          try Task.checkCancellation()
          frame.syncTimes = times
        }
      } catch { frame.showFailure(error) }
    }
    .task {
      do {
        for try await generation in owner.coverResetGeneration {
          try Task.checkCancellation()
          frame.generation = generation
        }
      } catch { frame.showFailure(error) }
    }
    .modifier(AppListEffects(frame: frame))
    .modifier(JournalSubscription(frame: frame, foreground: phase != .background))
  }
}
