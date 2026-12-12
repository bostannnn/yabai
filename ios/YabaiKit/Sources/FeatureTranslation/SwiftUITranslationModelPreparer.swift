import CoreModel
import Foundation
import Observation
@preconcurrency import Translation

protocol TranslationPreparationSession {
  func prepareTranslation() async throws
}
extension Translation.TranslationSession: TranslationPreparationSession {}

public enum TranslationPreparationError: Error { case noHost, promptEnded }

/// One presenter for the app. A request identity also distinguishes consecutive
/// requests for the same pair when SwiftUI coalesces configuration changes.
@MainActor @Observable
public final class SwiftUITranslationModelPreparer: TranslationModelPreparer {
  struct Request {
    let id: UUID
    let configuration: Translation.TranslationSession.Configuration
    let continuation: CheckedContinuation<Result<Void, any Error>, Never>
  }
  private(set) var current: Request?
  private(set) var waiting: [Request] = []
  private var attached = false
  private var started: UUID?

  public init() {}

  func attach() { attached = true }

  func detach() {
    attached = false
    let pending = waiting
    waiting.removeAll()
    if let current { finish(current.id, .failure(TranslationPreparationError.noHost)) }
    for request in pending {
      request.continuation.resume(returning: .failure(TranslationPreparationError.noHost))
    }
  }

  public func prepare(source: Locale.Language, target: Locale.Language) async throws {
    try Task.checkCancellation()
    guard attached else { throw TranslationPreparationError.noHost }
    let id = UUID()
    let result = await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        let request = Request(
          id: id, configuration: .init(source: source, target: target), continuation: continuation)
        if current == nil { current = request } else { waiting.append(request) }
      }
    } onCancel: {
      Task { @MainActor in self.cancel(id) }
    }
    // Detach may resume us before the main actor runs the cancellation handler.
    try Task.checkCancellation()
    try result.get()
  }

  private func cancel(_ id: UUID) {
    if let index = waiting.firstIndex(where: { $0.id == id }) {
      waiting.remove(at: index).continuation.resume(returning: .failure(CancellationError()))
    } else {
      finish(id, .failure(CancellationError()))
    }
  }

  private func finish(_ id: UUID, _ result: Result<Void, any Error>) {
    guard let active = current, active.id == id else { return }
    started = nil
    current = waiting.isEmpty ? nil : waiting.removeFirst()
    active.continuation.resume(returning: result)
  }

  private func begin(_ id: UUID) -> Bool {
    guard current?.id == id, started == nil else { return false }
    started = id
    return true
  }

  // The non-Sendable framework session never leaves the translation task.
  nonisolated func run(_ id: UUID, session: any TranslationPreparationSession) async {
    guard await begin(id) else { return }
    do {
      try Task.checkCancellation()
      try await session.prepareTranslation()
      try Task.checkCancellation()
      await finish(id, .success(()))
    } catch {
      // The SwiftUI task can disappear while the app-scoped download is still live.
      if Task.isCancelled || isCancellation(error) {
        await finish(id, .failure(TranslationPreparationError.promptEnded))
      } else {
        await finish(id, .failure(error))
      }
    }
  }
}
