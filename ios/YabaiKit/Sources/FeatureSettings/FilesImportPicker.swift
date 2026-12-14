import CoreModel
import SwiftUI
import UniformTypeIdentifiers

@MainActor @Observable public final class FilesImportState {
  public var isPresented = false
  public init() {}
  public func present() { isPresented = true }

  static func finish(
    _ result: Result<[URL], Error>, isPresented: Binding<Bool>,
    onFailure: (Error) -> Void = { _ in }, onPick: (URL) -> Void
  ) {
    isPresented.wrappedValue = false
    switch result {
    case .success(let urls):
      if let url = urls.first { onPick(url) }
    case .failure(let error):
      if !isCancellation(error), (error as? CocoaError)?.code != .userCancelled {
        onFailure(error)
      }
    }
  }
}

extension View {
  /// Pass the original security-scoped URL to the importer. DataLocal owns access and copying.
  @MainActor public func filesImportPicker(
    isPresented: Binding<Bool>,
    onFailure: @escaping @MainActor (Error) -> Void = { _ in },
    onPick: @escaping @MainActor (URL) -> Void
  ) -> some View {
    fileImporter(
      isPresented: isPresented, allowedContentTypes: [.item], allowsMultipleSelection: false,
      onCompletion: { result in
        FilesImportState.finish(result, isPresented: isPresented, onFailure: onFailure, onPick: onPick)
      },
      onCancellation: {
        FilesImportState.finish(
          .failure(CancellationError()), isPresented: isPresented, onPick: onPick)
      })
  }
}
