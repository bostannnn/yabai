package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class RemoteSourceAssemblyTest {
    @Test
    fun `health checks keep the existing order regardless of map iteration order`() {
        val checks = listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT).associateWith { source ->
            object : RemoteSourceHealthCheck {
                override val sourceType = source
                override suspend fun check() = RemoteSourceHealthCheckResult.NotConfigured
            }
        }
        assertEquals(
            listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT),
            RemoteSourceContributionsModule.provideRemoteSourceHealthChecks(checks).map { it.sourceType },
        )
    }

    @Test
    fun `absent source contributions assemble empty collections`() {
        assertTrue(RemoteSourceContributionsModule.provideRemoteSourceHealthChecks(emptyMap()).isEmpty())
        assertTrue(RemoteSourceContributionsModule.provideRemoteItemDownloadDataSources(emptyMap()).isEmpty())
        assertTrue(RemoteSourceContributionsModule.provideSourceProgressSyncs(emptyMap()).isEmpty())
        assertTrue(RemoteSourceContributionsModule.provideSourceRemoteJournalPushers(emptyMap()).isEmpty())
        assertTrue(AppListsModule.provideServerListStores(emptyMap()).all.isEmpty())
    }

    @Test
    fun `address preferences run only when requested and in existing source order`() = runTest {
        val calls = mutableListOf<SourceType>()
        val preferences = listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT).associateWith { source ->
            object : RemoteServerAddressPreference {
                override suspend fun preferPrimaryAddresses() {
                    calls += source
                }
            }
        }
        val preference = StoredSessionServerAddressPreference(preferences)
        assertTrue(calls.isEmpty())
        preference.preferPrimaryAddresses()
        assertEquals(listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT), calls)
        StoredSessionServerAddressPreference(emptyMap()).preferPrimaryAddresses()
        assertEquals(listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT), calls)
    }
}
