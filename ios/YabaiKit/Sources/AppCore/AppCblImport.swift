import CoreModel
import FeatureLists
import Foundation
import YabaiUI

@concurrent private func readOrder(_ url: URL) async throws -> CblReadingList? {
  try Task.checkCancellation()
  let scoped = url.startAccessingSecurityScopedResource()
  defer { if scoped { url.stopAccessingSecurityScopedResource() } }
  let bytes = try Data(contentsOf: url)
  return parseCbl(String(decoding: bytes, as: UTF8.self))
}

@concurrent private func matchedOrder(_ order: CblReadingList, url: URL, library: [ReadableItem]) async -> CblImport {
  let name = url.lastPathComponent
  let stem = name.utf16.lastIndex(of: 46).map { String(decoding: name.utf16[..<$0], as: UTF16.self) }
  return matchCbl(order, library, fallbackName: stem ?? (name.isEmpty ? "Reading order" : name))
}

extension AppListsViewModel {
  /// Run in the picker's lifetime. Once matched, the write belongs to the lists owner.
  public func importCbl(
    _ url: URL?, library: () -> [ReadableItem], onCreated: @escaping ListCallback, toast: @escaping ListsToast
  ) async throws {
    try await AppCblImport(model: self).run(url, library: library, onCreated: onCreated, toast: toast)
  }
}

@MainActor private struct AppCblImport {
  let model: AppListsViewModel

  func run(
    _ url: URL?, library: () -> [ReadableItem], onCreated: @escaping ListCallback, toast: @escaping ListsToast
  ) async throws {
    guard let url else { return }
    let result = try await runSuspendCatching { @Sendable in try await readOrder(url) }
    try Task.checkCancellation()
    guard case .success(let order?) = result else {
      toast(AppToastMessage(text: "That file isn't a reading order (.cbl)", icon: .error))
      return
    }
    let read = await matchedOrder(order, url: url, library: library())
    try Task.checkCancellation()
    model.createList(read.name, items: read.items) { id in
      onCreated(id)
      toast(AppToastMessage(text: read.summary, icon: .added))
    }
  }
}
