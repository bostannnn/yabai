import CoreCommon
import CoreModel
import SwiftUI
import YabaiUI

/// Queued issues still count until their files arrive. A reread needs the whole series.
public func librarySeriesMissing(
  issues: [ReadableItem], progress: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet
) -> [ReadableItem] {
  let unread = issues.filter { progress[$0.id]?.isComplete != true }
  return (unread.isEmpty ? issues : unread).filter { !onDevice.contains($0.id) }
}

func librarySeriesDownloadBatch(
  missing: [ReadableItem], queued: ModelStringSet, active: ModelStringSet
) -> (items: [ReadableItem], active: Bool) {
  let remaining = missing.filter { !queued.contains($0.id) && !active.contains($0.id) }
  return remaining.isEmpty ? (missing, !missing.isEmpty) : (remaining, false)
}

struct SeriesDownloadBatch: Equatable, Sendable {
  let items: [ReadableItem]
  let active: Bool
  let kind: LibrarySeriesKind

  var label: String {
    if items.isEmpty { return "On this device" }
    let count = libraryIntegerLabel(items.count, locale: .current)
    return active ? "Downloading \(count)" : "Download \(count)"
  }

  var question: String {
    let noun = items.count == 1 ? kind.singular : rootLower(kind.plural)
    return "\(label) \(noun)?"
  }
}

package typealias SeriesSizeRequest = @Sendable ([ReadableItem]) async throws -> Int64?

func downloadSizeLabel(_ bytes: Int64) -> String {
  guard bytes >= 1_000_000 else { return "Under 1 MB" }
  let megabytes = Double(bytes) / 1_000_000
  let step = megabytes < 100 ? 5 : 10
  let rounded = max(1, Int((megabytes / Double(step)).rounded())) * step
  if rounded < 1000 { return "About \(rounded) MB" }
  let tenths = Int64((megabytes / 100).rounded())
  return "About \(tenths / 10).\(tenths % 10) GB"
}

@MainActor @Observable package final class LibrarySeriesDownloads {
  private let scope: TaskScope
  package var hasCommand: Bool { batch != nil }
  private(set) var batch: SeriesDownloadBatch?
  private(set) var confirming = false
  private(set) var submitted = false
  private(set) var sizeLine: String?
  @ObservationIgnored private var request: Task<Void, Error>?
  @ObservationIgnored private var handoff: Task<Void, Error>?

  init(scope: TaskScope) { self.scope = scope }

  func replace(_ next: SeriesDownloadBatch?) {
    dismiss()
    handoff?.cancel()
    submitted = false
    batch = next
  }

  package func dismiss() {
    confirming = false
    request?.cancel()
    request = nil
    sizeLine = nil
  }

  func press(offline: Bool, sizeOf: SeriesSizeRequest?, openQueue: () -> Void) {
    guard let batch, !batch.items.isEmpty else { return }
    if batch.active { openQueue() }
    else if !offline { ask(sizeOf: sizeOf) }
  }

  @discardableResult
  func ask(sizeOf: SeriesSizeRequest?) -> Task<Void, Error>? {
    guard let batch, !batch.items.isEmpty, !batch.active, !submitted, !confirming else { return nil }
    confirming = true
    guard let sizeOf else { return nil }
    sizeLine = "Asking Kavita how large they are"
    let task = scope.launch { [weak self] in
      let bytes: Int64?
      try Task.checkCancellation()
      do { bytes = try await sizeOf(batch.items) }
      catch {
        try Task.checkCancellation()
        if error is CancellationError { throw error }
        bytes = nil
      }
      try await MainActor.run {
        try Task.checkCancellation()
        self?.sizeLine = bytes.flatMap { $0 > 0 ? downloadSizeLabel($0) : nil }
      }
    }
    request = task
    return task
  }

  @discardableResult
  func confirm(sleep: @escaping LibraryScreenSleep = libraryScreenSleep,
               download: ([ReadableItem]) -> Void) -> Task<Void, Error>? {
    guard let batch, confirming, !batch.active, !submitted else { return nil }
    dismiss()
    submitted = true
    let task = scope.launch { [weak self] in
      try await sleep(2_000)
      try await MainActor.run {
        try Task.checkCancellation()
        self?.submitted = false
      }
    }
    handoff = task
    download(batch.items)
    return task
  }
}

package struct LibrarySeriesDownloadCommand: View {
  let state: LibrarySeriesDownloads
  let offline: Bool
  let sizeOf: SeriesSizeRequest?
  let download: ([ReadableItem]) -> Void
  let openQueue: () -> Void

  package init(state: LibrarySeriesDownloads, offline: Bool, sizeOf: SeriesSizeRequest?,
               download: @escaping ([ReadableItem]) -> Void, openQueue: @escaping () -> Void) {
    self.state = state
    self.offline = offline
    self.sizeOf = sizeOf
    self.download = download
    self.openQueue = openQueue
  }

  package var body: some View {
    if let batch = state.batch {
      if batch.items.isEmpty {
        LibraryPileCommand(icon: .Check, label: batch.label)
      } else {
        LibraryPileCommand(icon: .Download, label: batch.label, count: batch.items.count) {
          state.press(offline: offline, sizeOf: sizeOf, openQueue: openQueue)
        }
        .disabled(!batch.active && (offline || state.submitted))
        .onLatest(of: offline) { _, off in if off { state.dismiss() } }
        .appDialog(isPresented: Binding(get: { state.confirming }, set: { if !$0 { state.dismiss() } })) {
          AppDialogCard(batch.question, subtitle: state.sizeLine) {
            EmptyView()
          } actions: {
            AppDialogDismissButton("Not now") { state.dismiss() }
            AppDialogConfirmButton("Download", enabled: !offline) {
              state.confirm(download: download)
            }
          }
        }
      }
    }
  }
}
