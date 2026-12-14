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
    TranslationService(
      engine: AppleTranslationEngine(preparer: preparer), preferencesStore: preferences.translation,
      scope: scope, deepLClient: DeepLClient(httpClient: deepLHTTP),
      deepLKeyStore: SecureDeepLKeyStore(storage: TranslationSecrets(storage: storage)))
  }
}
