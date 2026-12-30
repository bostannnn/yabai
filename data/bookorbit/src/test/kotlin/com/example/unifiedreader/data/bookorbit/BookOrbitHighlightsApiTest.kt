package com.example.unifiedreader.data.bookorbit

import io.ktor.http.HttpStatusCode
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BookOrbitHighlightsApiTest {
    private val active = "GET annotations?status=active&page=1&pageSize=100"

    @Test
    fun hubHasNoEditTimeAndTrashIsSeparate() = withApi(
        Exchange(active, fixture("highlight-active")),
        Exchange("GET annotations?status=trashed&page=1&pageSize=100", fixture("highlight-trashed")),
        Exchange("GET books/9/annotations", fixture("highlight-book")),
    ) {
        assertNull(annotations.hub(trashed = false).single().updatedAt)
        assertEquals("2026-01-02T03:06:05.000Z", annotations.hub(trashed = true).single().deletedAt)
        assertEquals("2026-01-02T03:05:05.000Z", annotations.getAnnotations(9).single().updatedAt)
    }

    @Test(expected = SerializationException::class)
    fun shortPageIsNotEvidenceOfDeletion() = withApi(
        Exchange(active, """{"items":[],"page":1,"pageSize":100,"total":1}"""),
    ) {
        annotations.hub(trashed = false)
        Unit
    }

    @Test
    fun createClearNoteTrashAndRestoreWithoutPurging() = withApi(
        Exchange("POST books/9/annotations", fixture("highlight-create"), HttpStatusCode.Created,
            """{"bookFileId":12,"cfi":"epubcfi(/6/2!/4/2,/1:0,/1:6)","text":"Sample","color":"#C084FC",
               "note":"Sample note","chapterTitle":"Sample chapter"}"""),
        Exchange("PATCH books/9/annotations/5", fixture("highlight-patch"), body = """{"note":null,"color":"#C084FC"}"""),
        Exchange("DELETE books/9/annotations/5"),
        Exchange("POST annotations/5/restore", Json.parseToJsonElement(fixture("highlight-active"))
            .jsonObject.getValue("items").jsonArray.single().toString()),
    ) {
        val mark = BookOrbitAnnotation(bookFileId = 12, cfi = "epubcfi(/6/2!/4/2,/1:0,/1:6)", text = "Sample",
            color = "#C084FC", note = "Sample note", chapterTitle = "Sample chapter")
        assertEquals("exact", annotations.createAnnotation(9, mark)?.positionStatus)
        assertNull(annotations.updateAnnotation(9, 5, BookOrbitAnnotationEdit(null, mark.color))?.note)
        annotations.deleteAnnotation(9, 5)
        assertEquals(5L, annotations.restoreAnnotation(5).id)
    }
}
