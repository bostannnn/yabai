package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class SourceSettingsOrderTest {
    private val actions = RemoteSourceSettingsActions(
        onDisplayNameChanged = {}, onBaseUrlChanged = {}, onBackupBaseUrlChanged = {},
        onUsernameChanged = {}, onPasswordChanged = {}, onConnect = {}, onSync = {},
        onPreloadCovers = {}, onRetryFailedCovers = {}, onCancelCoverPreload = {}, onClearCoverCache = {},
    )
    private val entries = listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.STUMP).map { source ->
        SourceSettingsEntry(source, RemoteSourceConnectionUiState(source), actions)
    }

    @Test
    fun `Settings entries follow a non-default rail order without replacing entry data`() {
        val order = listOf(SourceType.LOCAL, SourceType.STUMP, SourceType.GRIMMORY, SourceType.KAVITA)
        val sorted = orderedSourceSettingsEntries(entries, order)
        assertEquals(listOf(SourceType.STUMP, SourceType.GRIMMORY, SourceType.KAVITA), sorted.map { it.sourceType })
        sorted.forEach { entry -> assertSame(entries.single { it.sourceType == entry.sourceType }, entry) }
        assertEquals(
            listOf(SourceType.KAVITA, SourceType.STUMP, SourceType.GRIMMORY),
            orderedSourceSettingsEntries(entries, SourceType.entries.toList()).map { it.sourceType },
        )
    }

    @Test
    fun `entries missing from a saved order come last in declaration order`() {
        assertEquals(
            listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.STUMP),
            orderedSourceSettingsEntries(entries.reversed(), listOf(SourceType.GRIMMORY)).map { it.sourceType },
        )
    }

    @Test
    fun `Settings summaries retain the non-default rail order`() {
        val order = listOf(SourceType.LOCAL, SourceType.GRIMMORY, SourceType.STUMP, SourceType.KAVITA)
        assertEquals("Local, Grimmory, Stump, Kavita", drawerOrderSummary(order))
        val expected = order.map { source -> filterChipsSummary(listOf(source), emptyMap()) }.joinToString()
        assertEquals(expected, filterChipsSummary(order, emptyMap()))
    }
}
