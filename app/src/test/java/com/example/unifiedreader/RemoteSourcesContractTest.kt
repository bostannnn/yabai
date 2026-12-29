package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import dagger.Binds
import dagger.multibindings.IntoMap
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class RemoteSourcesContractTest {
    @Test
    fun `Hilt binds exactly one matching implementation for every remote source`() = runTest {
        val sources = RemoteSourceTestFixture(this).sources + (SourceType.BOOKORBIT to bookOrbitSource())
        // Every Hilt module that binds a server into the map; a server module moving out of app joins this list.
        val bindings = listOf(
            KavitaSourceModule::class.java,
            GrimmorySourceModule::class.java,
            BookOrbitSourceModule::class.java,
        )
            .flatMap { module -> module.declaredMethods.toList() }
            .filter { it.returnType == RemoteSource::class.java }
        val keys = bindings.map { it.getAnnotation(RemoteSourceKey::class.java).value }

        assertEquals(SourceType.entries.filterNot { it == SourceType.LOCAL }.toSet(), keys.toSet())
        assertEquals(keys.size, keys.distinct().size)
        bindings.forEach { binding ->
            assertTrue(binding.isAnnotationPresent(Binds::class.java))
            assertTrue(binding.isAnnotationPresent(IntoMap::class.java))
            val key = binding.getAnnotation(RemoteSourceKey::class.java).value
            val source = sources.getValue(key)
            assertEquals(source.javaClass, binding.parameterTypes.single())
            assertEquals(key, source.sourceType)
        }
    }

    private fun bookOrbitSource(): AppBookOrbitRemoteSource {
        val store = object : BookOrbitCredentialStore {
            override val sessionFlow = kotlinx.coroutines.flow.MutableStateFlow<BookOrbitStoredSession?>(null)
            override suspend fun save(session: BookOrbitStoredSession) { sessionFlow.value = session }
            override suspend fun clear() { sessionFlow.value = null }
        }
        val syncer = object : BookOrbitCatalogSyncer {
            override suspend fun connect(request: BookOrbitStoredSession) = error("Unexpected sign-in")
            override suspend fun sync(request: BookOrbitStoredSession, onProgress: (SourceSyncProgress) -> Unit) =
                error("Unexpected sync")
        }
        return AppBookOrbitRemoteSource(AppBookOrbitCoordinator(syncer, store, RemoteSourceConnectivityPolicy()), store)
    }

    @Test
    fun `Kavita capabilities match its implemented adapters`() = runTest {
        assertEquals(
            setOf(
                SourceCapability.LIBRARY_LIST,
                SourceCapability.FAST_SYNC,
                SourceCapability.COMIC_PAGE_STREAMING,
                SourceCapability.SERVER_COLLECTIONS,
                SourceCapability.READING_LISTS,
                SourceCapability.WANT_TO_READ,
                SourceCapability.JOURNAL_SESSION_PUSH,
                SourceCapability.BOOK_DESCRIPTIONS,
                SourceCapability.PROGRESS_SYNC,
            ),
            RemoteSourceTestFixture(this).kavita.capabilities,
        )
    }

    @Test
    fun `Grimmory capabilities include selective history refresh and magic shelves`() = runTest {
        assertEquals(
            setOf(
                SourceCapability.FAST_SYNC,
                SourceCapability.SERVER_SHELVES,
                SourceCapability.SMART_SHELVES,
                SourceCapability.JOURNAL_SESSION_PUSH,
                SourceCapability.BOOK_DESCRIPTIONS,
                SourceCapability.PROGRESS_SYNC,
            ),
            RemoteSourceTestFixture(this).grimmory.capabilities,
        )
    }
}
