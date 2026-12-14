public protocol AppStartupTasks: Sendable {
  func initialize() async throws
}
