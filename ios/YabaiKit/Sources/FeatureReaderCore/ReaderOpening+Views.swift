import SwiftUI
import YabaiUI

private struct LocalReaderOpening: EnvironmentKey {
  static let defaultValue: ReaderOpeningState? = nil
}
extension EnvironmentValues {
  public var readerOpening: ReaderOpeningState? {
    get { self[LocalReaderOpening.self] }
    set { self[LocalReaderOpening.self] = newValue }
  }
}
public struct ReportReaderOpening: View {
  private let revision = UUID()
  let status: ReaderOpenStatus
  let colors: ReaderPageColors?
  let retry: (@MainActor @Sendable () -> Void)?
  @Environment(\.readerOpening) private var opening
  public init(
    status: ReaderOpenStatus, colors: ReaderPageColors? = nil,
    retry: (@MainActor @Sendable () -> Void)? = nil
  ) {
    self.status = status
    self.colors = colors
    self.retry = retry
  }
  public var body: some View {
    // A new report value must also refresh the callback when status and colors stay equal.
    // Publish after evaluation, as Compose's SideEffect does, rather than mutating in body.
    EmptyView().onChange(of: revision, initial: true) { _, _ in report() }
  }
  private func report() {
    opening?.status = status
    if let colors { opening?.colors = colors }
    opening?.retry = retry
  }
}
