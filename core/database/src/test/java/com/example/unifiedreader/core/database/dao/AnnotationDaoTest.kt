package com.example.unifiedreader.core.database.dao

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AnnotationDaoTest {
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var dao: AnnotationDao

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(),
            UnifiedReaderDatabase::class.java,
        )
            .allowMainThreadQueries()
            .build()
        dao = database.annotationDao()
    }

    @After
    fun tearDown() {
        database.close()
    }

    @Test
    fun `only the requested book's marks appear in progression, creation time and id order`() = runBlocking {
        val laterTime = 20L
        val laterPosition = 0.75
        val first = annotation("d", createdAt = laterTime)
        // Edited last: the order follows when a mark was made, not when it was changed.
        val second = annotation("b", progression = laterPosition).copy(updatedAtEpochMillis = laterTime + 1)
        val third = annotation("c", progression = laterPosition)
        val last = annotation("a", progression = laterPosition, createdAt = laterTime)
        dao.upsert(last)
        dao.upsert(third)
        dao.upsert(second)
        dao.upsert(first)
        dao.upsert(annotation("e").copy(itemId = "grimmory:other"))

        assertEquals(listOf(first, second, third, last), dao.observeForItem(first.itemId).first())
    }

    @Test
    fun `upsert replaces a mark by id`() = runBlocking {
        val original = annotation("a")
        val edited = original.copy(color = "blue", note = "Read again")
        dao.upsert(original)
        dao.upsert(edited)

        assertEquals(edited, dao.findById(original.id))
        assertEquals(listOf(edited), dao.observeForItem(original.itemId).first())
    }

    @Test
    fun `deleteById removes only the requested mark`() = runBlocking {
        val removed = annotation("a")
        val kept = annotation("b")
        dao.upsert(removed)
        dao.upsert(kept)

        dao.deleteById(removed.id)

        assertNull(dao.findById(removed.id))
        assertEquals(listOf(kept), dao.observeForItem(removed.itemId).first())
    }

    @Test
    fun `markDeleted hides the mark and keeps both timestamps on its tombstone`() = runBlocking {
        val mark = annotation("a").copy(remoteId = "remote-a")
        val kept = annotation("b")
        val deletedAt = 30L
        dao.upsert(mark)
        dao.upsert(kept)

        dao.markDeleted(mark.id, deletedAt)

        assertEquals(listOf(kept), dao.observeForItem(mark.itemId).first())
        assertEquals(
            mark.copy(deletedAtEpochMillis = deletedAt, updatedAtEpochMillis = deletedAt),
            dao.findById(mark.id),
        )
    }

    @Test
    fun claimAndMergeOnlyMoveTheFirstOwnersBookOrbitHighlights() = runBlocking {
        val first = annotation("a").copy(sourceType = "BOOKORBIT", itemId = "bookorbit:item:1")
        val second = first.copy(id = "b", owner = "second")
        val bookmark = first.copy(id = "c", kind = "bookmark")
        val local = annotation("d")
        listOf(first, second, bookmark, local).forEach(dao::upsert)
        dao.claim("BOOKORBIT", "first")
        dao.claim("BOOKORBIT", "second")
        dao.moveItem(first.itemId, "target", "library", "first")
        assertEquals("target", dao.forOwner("BOOKORBIT", "first").single().itemId)
        assertEquals(second, dao.forOwner("BOOKORBIT", "second").single())
        assertNull(dao.findById("c"))
        assertEquals(local, dao.findById("d"))
    }

    @Test
    fun unclaimedHighlightsAreInvisibleUntilClaimed() = runBlocking {
        val row = annotation("Sample").copy(sourceType = "BOOKORBIT")
        dao.upsert(row)
        assertEquals(emptyList<AnnotationEntity>(), dao.observeForItem(row.itemId, "Sample owner").first())
        assertEquals(emptyList<AnnotationEntity>(), dao.observeForItem(row.itemId).first())
        assertEquals(emptyList<AnnotationEntity>(), dao.waiting("BOOKORBIT", "Sample owner").first())
        dao.markDeleted(row.id, 4)
        dao.deleteById(row.id)
        dao.claim("BOOKORBIT", "Sample owner")
        assertEquals(row.id, dao.observeForItem(row.itemId, "Sample owner").first().single().id)
        assertNull(dao.findById(row.id, "Sample other"))
    }

    private fun annotation(id: String, progression: Double = 0.0, createdAt: Long = 1L) = AnnotationEntity(
        id = id,
        itemId = "grimmory:7",
        sourceType = "GRIMMORY",
        libraryId = "grimmory:lib",
        kind = "highlight",
        cfi = null,
        locatorJson = """{"href":"chapter.xhtml"}""",
        text = "A passage",
        note = null,
        color = "yellow",
        style = "highlight",
        chapterTitle = null,
        progression = progression,
        createdAtEpochMillis = createdAt,
        updatedAtEpochMillis = createdAt,
        remoteId = null,
        remoteUpdatedAtEpochMillis = null,
        syncState = null,
        deletedAtEpochMillis = null,
    )
}
