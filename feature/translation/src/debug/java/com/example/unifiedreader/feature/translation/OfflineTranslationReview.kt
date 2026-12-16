package com.example.unifiedreader.feature.translation

import kotlinx.coroutines.CoroutineScope

/** Keep the release constructor internal. Only test callers supply isolated models, keys and transport. */
fun offlineTranslationReview(
    engine: TranslationEngine,
    preferences: TranslationPreferencesStore,
    scope: CoroutineScope,
    client: DeepLClient,
    keys: DeepLKeyStore,
): TranslationService = TranslationService(engine, preferences, scope, client, keys)
