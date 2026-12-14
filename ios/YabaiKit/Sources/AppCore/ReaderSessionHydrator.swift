public protocol ReaderSessionHydrator: Sendable {
  func hydrate() async throws
}
public protocol StartupReaderSessionCacheSeeder: Sendable {
  func seedForStartupItemIds(itemIds: [String]) async throws
}
