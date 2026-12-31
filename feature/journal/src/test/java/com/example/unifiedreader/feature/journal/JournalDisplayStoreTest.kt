package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SourceType.BOOKORBIT
import com.example.unifiedreader.core.model.SourceType.GRIMMORY
import com.example.unifiedreader.core.model.SourceType.KAVITA
import com.example.unifiedreader.core.model.remoteItemId
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.launchIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class JournalDisplayStoreTest {
    @Test
    fun `timings distinguish separate and coalesced inputs without printing their contents`() {
        val inputs = JournalPerfInputs()
        val first = JournalSnapshot()
        val catalog = Any()
        assertEquals("records+catalogue+source", inputs.trigger(first, catalog, grimmory))
        assertEquals("source", inputs.trigger(first, catalog, orbit))
        val next = Any()
        assertEquals("catalogue", inputs.trigger(first, next, orbit))
        assertEquals("records", inputs.trigger(JournalSnapshot(), next, orbit))
    }

    private val raw = MutableSharedFlow<JournalSnapshot>(replay = 1)
    private val writes = mutableListOf<JournalSourceChoice>()
    private val grimmory = JournalSourceChoice(GRIMMORY)
    private val orbit = JournalSourceChoice(BOOKORBIT)
    private val all = JournalSourceChoice.All

    private fun TestScope.newStore(): JournalDisplayStore {
        val store = JournalDisplayStore(raw, flowOf(emptyList()), backgroundScope, StandardTestDispatcher(testScheduler))
        store.display.launchIn(backgroundScope)
        store.setRail(GRIMMORY)
        return store
    }

    private fun preference(saved: JournalSourceChoice?) = JournalDisplayStore.Preference(saved) { writes.add(it) }

    private suspend fun history(vararg sources: SourceType) {
        raw.emit(JournalSnapshot(sessions = sources.map {
            figureSession(journalDate("2026-12-29"), 30, it.remoteItemId("1")).copy(sourceType = it)
        }))
    }

    private fun TestScope.shown(store: JournalDisplayStore, expected: JournalSourceChoice): JournalDisplay {
        testScheduler.runCurrent()
        val display = checkNotNull(store.display.value)
        assertEquals(expected, display.choice)
        return display
    }

    @Test
    fun `warmup waits for records and follows the rail even with a single source without saving`() = runTest {
        val store = newStore()
        store.prepare { preference(null) }
        testScheduler.runCurrent()
        assertNull(store.display.value)
        history(GRIMMORY)
        assertTrue(shown(store, grimmory).tabs(emptyList()) {}.isEmpty())
        history(GRIMMORY, BOOKORBIT)
        assertEquals(GRIMMORY, shown(store, grimmory).snapshot.sessions.single().sourceType)
        store.setRail(BOOKORBIT)
        assertEquals(BOOKORBIT, shown(store, orbit).snapshot.sessions.single().sourceType)
        assertTrue(writes.isEmpty())
    }

    @Test
    fun `a partial sync with two other servers cannot pin All`() = runTest {
        val store = newStore()
        history(KAVITA, BOOKORBIT)
        store.prepare { preference(null) }
        assertEquals(2, shown(store, all).snapshot.sessions.size)
        history(KAVITA, BOOKORBIT, GRIMMORY)
        assertEquals(GRIMMORY, shown(store, grimmory).snapshot.sessions.single().sourceType)
        assertTrue(writes.isEmpty())
    }

    @Test
    fun `tapping the selected server pins it across rail changes and recreation`() = runTest {
        val store = newStore()
        history(GRIMMORY, BOOKORBIT)
        store.prepare { preference(null) }
        shown(store, grimmory).tabs(emptyList(), store::choose).single { it.selected }.onClick()
        store.setRail(BOOKORBIT)
        shown(store, grimmory)
        val restored = newStore()
        restored.setRail(BOOKORBIT)
        restored.prepare { preference(writes.single()) }
        shown(restored, grimmory)
        assertEquals(listOf(grimmory), writes)
    }

    @Test
    fun `an explicit All during fallback survives sync rail changes and recreation`() = runTest {
        val store = newStore()
        history(KAVITA, BOOKORBIT)
        store.prepare { preference(null) }
        shown(store, all).tabs(emptyList(), store::choose).first().onClick()
        store.setRail(BOOKORBIT)
        history(GRIMMORY, BOOKORBIT, KAVITA)
        assertEquals(3, shown(store, all).snapshot.sessions.size)
        val restored = newStore()
        restored.prepare { preference(writes.single()) }
        shown(restored, all)
        assertEquals(listOf(all), writes)
    }

    @Test
    fun `remembered source returns after temporary loss of history`() = runTest {
        val store = newStore()
        store.prepare { preference(orbit) }
        history(GRIMMORY, BOOKORBIT)
        shown(store, orbit)
        history(GRIMMORY, KAVITA)
        shown(store, all)
        history(GRIMMORY, BOOKORBIT)
        shown(store, orbit)
        assertTrue(writes.isEmpty())
    }

    @Test
    fun `tap during preference read wins and is saved once`() = runTest {
        val store = newStore()
        history(GRIMMORY, BOOKORBIT)
        val read = CompletableDeferred<JournalDisplayStore.Preference>()
        val preparing = launch { store.prepare { read.await() } }
        testScheduler.runCurrent()
        assertNull(store.display.value)
        store.choose(orbit)
        shown(store, orbit)
        read.complete(preference(grimmory))
        preparing.join()
        shown(store, orbit)
        assertEquals(listOf(orbit), writes)
    }
}
