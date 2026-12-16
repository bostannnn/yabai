import CoreCommon
import DataRepository
import FeatureTranslation
import Foundation

private struct TranslationSecrets: DeepLSecretStorage {
  let storage: any SessionSecureStorage
  func read(account: String) throws -> Data? { try storage.read(account: account) }
  func write(account: String, data: Data) throws { try storage.write(account: account, data: data) }
  func delete(account: String) throws { try storage.delete(account: account) }
}

extension AppStores {
  @MainActor func translationService(
    scope: TaskScope, preparer: SwiftUITranslationModelPreparer
  ) -> TranslationService {
    #if DEBUG && targetEnvironment(simulator)
      if let fixture = storage as? OfflineTranslationFixture {
        precondition(deepLHTTP.configuration.protocolClasses?.first == OfflineTranslationProtocol.self)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
          CFNotificationName("com.example.unifiedreader.offlineTranslationReady" as CFString), nil, nil, true)
        return TranslationService(
          engine: fixture, preferencesStore: fixture, scope: scope,
          deepLClient: DeepLClient(httpClient: deepLHTTP),
          deepLKeyStore: SecureDeepLKeyStore(storage: TranslationSecrets(storage: fixture)))
      }
    #endif
    return TranslationService(
      engine: AppleTranslationEngine(preparer: preparer), preferencesStore: preferences.translation,
      scope: scope, deepLClient: DeepLClient(httpClient: deepLHTTP),
      deepLKeyStore: SecureDeepLKeyStore(storage: TranslationSecrets(storage: storage)))
  }
}
