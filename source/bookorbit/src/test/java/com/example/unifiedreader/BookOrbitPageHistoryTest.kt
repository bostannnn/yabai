package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.JournalReadingSessionInput
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitPageHistoryTest {
    private val item = orbitItem(1, 2, FormatType.CBZ)
    private var length = 0
    private var measurement = """"endProgress":40,"progressDelta":30"""
    private var file = 2
    private var metadata = 0

    private fun answer(call: OrbitCall) = when (call.route) {
        "GET books/1" -> """{"id":1,"pageCount":$metadata}"""
        "GET reading-history", "GET books/1/reading-attempts" ->
            """{"total":1,"items":[{"id":7,"bookId":1,"outcome":"completed","endedOn":"2025-01-02"}]}"""
        "GET reading-timeline/days" -> """{"days":[{"sittings":[{"bookId":1,"sessions":[
            {"id":5,"startedAt":"1970-01-01T00:00:20Z","endedAt":"1970-01-01T00:00:50Z",
            "durationSeconds":30,"progressFrom":10,"progressTo":40}
        ]}]}]}"""
        "GET books/1/sessions" -> """{"total":1,"items":[
            {"id":5,"bookFileId":$file,"startedAt":"1970-01-01T00:00:20Z","endedAt":"1970-01-01T00:00:50Z",
            "durationSeconds":30,$measurement}
        ]}"""
        "GET cbz/files/3/pages" -> """{"pageCount":200}"""
        "GET cbz/files/2/pages" -> """{"pageCount":$length}"""
        else -> error(call.route)
    }

    @Test
    fun openingAnotherAccountOrFileCannotChangePulledRows() = runTest {
        length = 30
        OrbitReadingDevice(::answer).use { device ->
            device.pull(item, timeline = true)
            device.rows.openedArchive(device.session, item.copy(remoteFileId = "3"), 45)
            val old = device.session
            device.credentials.save(old.copy(userId = 99))
            device.rows.openedArchive(old, item, 55)
            assertEquals(30, device.rows.snapshot().getValue(item.id).sessions.single().pageCount)
            length = 0
            device.pull(item, timeline = true)
            assertEquals(null, device.rows.snapshot().getValue(item.id).sessions.single().pageCount)
            device.rows.openedArchive(device.session, item, 55)
            device.pull(item, timeline = true)
            assertEquals(55, device.rows.snapshot().getValue(item.id).sessions.single().pageCount)
        }
    }

    @Test
    fun unverifiedLengthOfMatchedSittingIsNotAFileCount() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.journal.recordReadingSession(
                JournalReadingSessionInput(item, 20_000, 50_000, pageCount = 40, syncState = SyncState.CLEAN),
            )
            device.pull(item, timeline = true)
            assertEquals(null, device.rows.snapshot().getValue(item.id).sessions.single().pageCount)
        }
    }

    @Test
    fun restartKeepsVerifiedLengthAndFractionsOnlyForTheSessionsFile() = runTest {
        val name = java.util.UUID.randomUUID().toString()
        measurement = """"endProgress":24,"progressDelta":23"""
        length = 100
        OrbitReadingDevice(name, ::answer).use { device ->
            device.credentials.save(device.session.copy(userId = 7))
            val pages = BookOrbitPageSource(
                device.credentials, device.server, RemoteSourceConnectivityPolicy(), backgroundScope, history = device.rows,
            )
            assertEquals(100, pages.observePages(item).first().size)
            device.pull(item, timeline = true)
            pages.clear()
            assertEquals(0, pages.getPages(item).size)
        }
        length = 0
        OrbitReadingDevice(name, ::answer).use { device ->
            device.credentials.save(device.session.copy(userId = 7))
            device.pull(item, timeline = true)
            suspend fun sitting() = device.rows.snapshot().getValue(item.id).sessions.single()
            assertEquals(100, sitting().pageCount)
            assertEquals(0.01, sitting().fromPercent)
            assertEquals(0.24, sitting().toPercent)
            assertEquals(null, sitting().fromPage)
            assertEquals(null, sitting().toPage)
            assertEquals(0, device.calls.count { it.route.endsWith("/pages") })
            file = 3
            device.pull(item, timeline = true)
            assertEquals(200, sitting().pageCount)
            device.rows.openedArchive(device.session, item, 100)
            assertEquals(200, sitting().pageCount)
        }
    }

    @Test
    fun metadataCannotValidateArchiveAndExplicitNullClearsCleanMeasurement() = runTest {
        metadata = 999
        OrbitReadingDevice(::answer).use { device ->
            val card = item.copy(pageCount = 500)
            device.pull(card, timeline = true)
            suspend fun sitting() = device.rows.snapshot().getValue(item.id).sessions.single()
            assertEquals(null, sitting().pageCount)
            assertEquals(0.4, sitting().toPercent)
            measurement = """"format":"cbz""""
            device.pull(card, timeline = true)
            assertEquals(0.4, sitting().toPercent)
            measurement = """"endProgress":null,"progressDelta":null"""
            device.pull(card, timeline = true)
            assertEquals(null, sitting().fromPercent)
            assertEquals(null, sitting().toPercent)
        }
    }

    @Test
    fun clearedMeasurementCannotConsumeAnOverlappingLocalEdit() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.pull(item, timeline = true)
            val previous = device.rows.snapshot().getValue(item.id).sessions.single()
            val edit = previous.copy(syncState = SyncState.DIRTY, remoteSessionId = null)
            val cleared = com.example.unifiedreader.data.bookorbit.BookOrbitSession(
                id = 5, bookId = 1, bookFileId = 2, durationSeconds = 30,
                startedAt = "1970-01-01T00:00:20Z", endedAt = "1970-01-01T00:00:50Z",
                hasStart = true, hasEnd = true,
            )
            assertEquals(edit, item.orbitSessions(listOf(cleared), listOf(edit)).single())
            val linked = edit.copy(remoteSessionId = "5")
            assertEquals(linked, item.orbitSessions(listOf(cleared), listOf(linked)).single())
        }
    }

    @Test
    fun completionLinkedToTheOtherFileDoesNotUseThePrimaryLength() = runTest {
        length = 100
        file = 3
        measurement = """"endProgress":100,"progressDelta":30,"attemptId":7"""
        OrbitReadingDevice(::answer).use { device ->
            device.pull(item, timeline = true)
            device.rows.openedArchive(device.session, item, 100)
            val history = device.rows.snapshot().getValue(item.id)
            assertEquals(200, history.events.single().pageCount)
            assertEquals(200, history.sessions.single().pageCount)
        }
    }

    @Test
    fun twoArchiveFilesKeepDistinctLengthsEvenAfterAPrimaryFormatChange() = runTest {
        length = 100
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET reading-timeline/days" -> answer(call).replace("\"id\":5", "\"id\":5, \"format\":\"cbz\"")
                "GET books/1/sessions" -> {
                    val records = listOf(2, 3).joinToString { id ->
                        """{"id":$id,"bookFileId":$id,"format":"cbz","startedAt":"1970-01-01T00:00:20Z",
                            "endedAt":"1970-01-01T00:00:50Z","durationSeconds":30,$measurement}"""
                    }
                    """{"total":2,"items":[$records]}"""
                }
                else -> answer(call)
            }
        }.use { device ->
            device.pull(item.copy(format = FormatType.EPUB, remoteFileId = "4", pageCount = 500), timeline = true)
            val rows = device.rows.snapshot().getValue(item.id).sessions
            assertEquals(mapOf("2" to 100, "3" to 200), rows.associate { it.remoteSessionId to it.pageCount })
        }
    }

    @Test
    fun freshDeviceGetsArchiveLengthAndFractions() = runTest {
        length = 30
        OrbitReadingDevice(::answer).use { device ->
            device.pull(item, timeline = true)
            val history = device.rows.snapshot().getValue(item.id)
            assertEquals(30, history.events.single().pageCount)
            val sitting = history.sessions.single()
            assertEquals(30, sitting.pageCount)
            assertEquals(0.1, sitting.fromPercent)
            assertEquals(0.4, sitting.toPercent)
        }
    }

    @Test
    fun openingRepairsPreviousHistoryAndNextPullKeepsIt() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.pull(item, timeline = true)
            assertEquals(null, device.rows.snapshot().getValue(item.id).sessions.single().pageCount)
            length = 35
            val pages = BookOrbitPageSource(
                device.credentials, device.server, RemoteSourceConnectivityPolicy(), backgroundScope, history = device.rows,
            )
            assertEquals(35, pages.observePages(item).first().size)
            val history = device.rows.snapshot().getValue(item.id)
            assertEquals(35, history.sessions.single().pageCount)
            assertEquals(35, history.events.single().pageCount)
            length = 0
            device.pull(item, timeline = true)
            assertEquals(history, device.rows.snapshot().getValue(item.id))
        }
    }
}
