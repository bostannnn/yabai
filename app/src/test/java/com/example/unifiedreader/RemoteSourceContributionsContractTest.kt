package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import dagger.Binds
import dagger.Provides
import dagger.multibindings.IntoMap
import dagger.multibindings.Multibinds
import java.lang.reflect.Method
import java.lang.reflect.ParameterizedType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class RemoteSourceContributionsContractTest {
    @Test
    fun `every server contributes its cover and connectivity implementations`() {
        assertBindings(RemoteCoverDataSource::class.java, mapOf(
            SourceType.KAVITA to KavitaCoverDataSource::class.java,
            SourceType.GRIMMORY to GrimmoryCoverDataSource::class.java,
            SourceType.BOOKORBIT to BookOrbitCoverRepository::class.java,
        ))
        assertBindings(SourceCoverAccess::class.java, mapOf(
            SourceType.KAVITA to KavitaCoverAccess::class.java,
            SourceType.GRIMMORY to GrimmoryCoverAccess::class.java,
            SourceType.BOOKORBIT to BookOrbitCoverAccess::class.java,
        ))
        assertBindings(RemoteSourceHealthCheck::class.java, mapOf(
            SourceType.KAVITA to KavitaRemoteSourceHealthCheck::class.java,
            SourceType.GRIMMORY to GrimmoryRemoteSourceHealthCheck::class.java,
            SourceType.BOOKORBIT to BookOrbitServer::class.java,
        ))
        assertBindings(RemoteServerAddressPreference::class.java, mapOf(
            SourceType.KAVITA to KavitaCredentialStore::class.java,
            SourceType.GRIMMORY to GrimmoryCredentialStore::class.java,
            SourceType.BOOKORBIT to BookOrbitCredentialStore::class.java,
        ))
    }

    @Test
    fun `all servers contribute downloads and only write-capable servers contribute pushers`() {
        assertBindings(RemoteItemDownloadDataSource::class.java, mapOf(
            SourceType.KAVITA to KavitaContentRepository::class.java,
            SourceType.GRIMMORY to GrimmoryContentRepository::class.java,
            SourceType.BOOKORBIT to BookOrbitContentRepository::class.java,
        ))
        assertBindings(SourceProgressSync::class.java, mapOf(
            SourceType.KAVITA to KavitaProgressSyncService::class.java,
            SourceType.GRIMMORY to GrimmoryProgressSyncService::class.java,
            SourceType.BOOKORBIT to BookOrbitProgressSyncService::class.java,
        ))
        assertBindings(SourceRemoteJournalPusher::class.java, mapOf(
            SourceType.KAVITA to KavitaSourceJournalPusher::class.java,
            SourceType.GRIMMORY to GrimmorySourceJournalPusher::class.java,
            SourceType.BOOKORBIT to BookOrbitSourceJournalPusher::class.java,
        ))
    }

    @Test
    fun `reader contributions preserve each server's implemented subset`() {
        assertBindings(SourceComicPages::class.java, mapOf(
            SourceType.KAVITA to KavitaPageSource::class.java,
            SourceType.BOOKORBIT to BookOrbitPageSource::class.java,
        ))
        assertBindings(RemoteBookDescriptionSource::class.java, mapOf(
            SourceType.KAVITA to KavitaBookDescriptionSource::class.java,
            SourceType.GRIMMORY to GrimmoryBookDescriptionSource::class.java,
            SourceType.BOOKORBIT to BookOrbitBookDescriptionSource::class.java,
        ))
        assertBindings(SourceDocumentReadCache::class.java, mapOf(
            SourceType.GRIMMORY to GrimmoryDocumentReadCache::class.java,
            SourceType.BOOKORBIT to BookOrbitDocumentReadCache::class.java,
        ))
    }

    @Test
    fun `list contributions retain their server and client order`() {
        val expected = mapOf(
            SourceType.KAVITA to listOf(
                UnifiedReaderDatabase::class.java, KavitaReadingListClientAdapter::class.java, KavitaCollectionClientAdapter::class.java,
            ),
            SourceType.GRIMMORY to listOf(
                UnifiedReaderDatabase::class.java, GrimmoryMagicShelfClientAdapter::class.java, GrimmoryShelfClientAdapter::class.java,
            ),
            SourceType.BOOKORBIT to listOf(BookOrbitShelfStore::class.java),
        )
        val bindings = contributions().filter { it.second.returnType == List::class.java }
        assertEquals(expected.size, bindings.size)
        assertEquals(expected.keys, bindings.map { it.first }.toSet())
        bindings.forEach { (source, binding) ->
            assertEquals(source, binding.getAnnotation(RemoteSourceKey::class.java).value)
            assertEquals(expected.getValue(source), binding.parameterTypes.toList())
            assertTrue(binding.isAnnotationPresent(Provides::class.java))
        }
    }

    @Test
    fun `all contribution maps have empty multibinding declarations`() {
        val declarations = moduleMethods(EmptyRemoteSourceContributionsModule::class.java)
            .filter { it.isAnnotationPresent(Multibinds::class.java) }
        val values = declarations.map { method ->
            val map = method.genericReturnType as ParameterizedType
            assertEquals(Map::class.java, map.rawType)
            assertEquals(SourceType::class.java, map.actualTypeArguments.first())
            val value = map.actualTypeArguments.last()
            (value as? ParameterizedType)?.rawType ?: value
        }
        val expected = contributions().map { it.second.returnType }.toSet()
        assertEquals(expected, values.toSet())
        assertEquals(expected.size, values.size)
    }

    private fun assertBindings(value: Class<*>, expected: Map<SourceType, Class<*>>) {
        val bindings = contributions().filter { it.second.returnType == value }
        assertEquals(expected.size, bindings.size)
        assertEquals(expected.keys, bindings.map { it.first }.toSet())
        bindings.forEach { (source, binding) ->
            assertEquals(source, binding.getAnnotation(RemoteSourceKey::class.java).value)
            assertEquals(expected.getValue(source), binding.parameterTypes.single())
            assertTrue(binding.isAnnotationPresent(Binds::class.java) || binding.isAnnotationPresent(Provides::class.java))
        }
    }

    private fun contributions(): List<Pair<SourceType, Method>> = listOf(
        SourceType.KAVITA to KavitaSourceModule::class.java,
        SourceType.GRIMMORY to GrimmorySourceModule::class.java,
        SourceType.BOOKORBIT to BookOrbitSourceModule::class.java,
    ).flatMap { (source, module) ->
        moduleMethods(module).filter { it.isAnnotationPresent(IntoMap::class.java) }.map { source to it }
    }

    private fun moduleMethods(module: Class<*>): List<Method> =
        module.declaredMethods.toList() + module.declaredClasses.flatMap(::moduleMethods)
}
