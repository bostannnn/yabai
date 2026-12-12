import SwiftUI
import UniformTypeIdentifiers

@MainActor @Observable public final class FilesImportState {
  public var isPresented = false
  public init() {}
  public func present() { isPresented = true }

  static func finish(
    _ result: Result<[URL], Error>, isPresented: Binding<Bool>, onPick: (URL) -> Void
  ) {
    isPresented.wrappedValue = false
    if case .success(let urls) = result, let url = urls.first { onPick(url) }
  }
}

extension View {
  /// Pass the original security-scoped URL to the importer. DataLocal owns access and copying.
  @MainActor public func filesImportPicker(
    isPresented: Binding<Bool>,
    onPick: @escaping @MainActor (URL) -> Void
  ) -> some View {
    fileImporter(
      isPresented: isPresented, allowedContentTypes: [.item], allowsMultipleSelection: false,
      onCompletion: { result in
        FilesImportState.finish(result, isPresented: isPresented, onPick: onPick)
      },
      onCancellation: {
        FilesImportState.finish(
          .failure(CancellationError()), isPresented: isPresented, onPick: onPick)
      })
  }
}
