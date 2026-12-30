package com.example.unifiedreader

import io.ktor.http.HttpStatusCode
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals

internal const val SAMPLE_MARK = "2026-03-01T10:00:00Z"
internal const val SAMPLE_NEWER = "2026-03-02T10:00:00Z"

internal fun OrbitCall.sortField(): String {
    val sort = json.getValue("sort").jsonArray.single().jsonObject
    assertEquals("200", json.getValue("pagination").jsonObject["size"].toString())
    return sort.getValue("field").jsonPrimitive.content.also {
        if (it != "addedAt") assertEquals("desc", sort.getValue("dir").jsonPrimitive.content)
    }
}

internal fun OrbitCall.number() = json.getValue("pagination").jsonObject.getValue("page").toString().toInt()

internal class OrbitLightSample(val count: Int = 16_000) {
    var updates = listOf<Int>()
    var further = false
    var replaceSecondFile = false
    var newReading = emptyList<Int>()
    var extraRead = false
    var tie = false
    var tiedBook = 1
    var fail = false
    var supplyReadTime = false
    var series = false
    var sibling = false
    var brokenDate = false
    var instance = "Sample"
    var version = "3.14.0"
    var failAt = 0
    private val active = minOf(count, 300)

    private fun sampleCard(id: Int): String {
        val updated = if (brokenDate && id == 1) "Sample" else if (id in updates) SAMPLE_NEWER else SAMPLE_MARK
        val newVolume = series && id > count
        val existingVolume = sibling && id == 1
        val fields = buildString {
            append(""","updatedAt":"$updated","title":"Sample $id""")
            if (updated == SAMPLE_NEWER) append(" updated")
            append('"')
            if (newVolume || existingVolume) append(""","seriesId":7,"seriesName":"Sample series","seriesIndex":"1"""")
            appendReading(id)
        }
        val file = if (replaceSecondFile && id == 2) 12 else id
        return card(id).replace(":3058,", ":$file,").dropLast(1) + fields + "}"
    }

    private fun StringBuilder.appendReading(id: Int) {
        val advanced = further && id == 2
        if (supplyReadTime && id <= active) {
            val read = if (id in newReading || advanced) SAMPLE_NEWER else SAMPLE_MARK
            append(""","lastReadAt":"$read"""")
        }
        if (tie && id == tiedBook) append(""","ratingExact":3.5""")
        if (id > active) {
            append(""","readStatus":null,"readingProgress":null""")
        } else {
            append(""","readStatus":{"status":"read"},"readingProgress":${if (advanced) 85 else 75}""")
        }
    }

    private fun books(call: OrbitCall): String {
        val number = call.number()
        val sort = call.sortField()
        val first = when (sort) {
            "updatedAt" -> updates
            "lastReadAt" -> if (further) listOf(2) else newReading
            else -> emptyList()
        }
        val total = count + updates.count { it > count }
        val prefix = first.toSet()
        val ids = first.asSequence() + (1..total).asSequence().filterNot { it in prefix }
        return page(number, total, ids.drop(number * 200).take(200).joinToString { sampleCard(it) })
    }

    private fun history(call: OrbitCall): String {
        val offset = if ("offset=200" in call.query) 200 else 0
        val total = active + if (extraRead) 1 else 0
        val rows = (total downTo 1).drop(offset).take(200).joinToString {
            val book = if (it > active) count else it
            """{"id":$it,"bookId":$book,"outcome":"completed","endedOn":"2026-03-01"}"""
        }
        return """{"total":$total,"offset":$offset,"items":[$rows]}"""
    }

    fun answer(call: OrbitCall): String? = when (call.route) {
        "GET app-info" -> """{"instanceId":"$instance","version":"$version","features":["reading-timeline"]}"""
        "GET auth/me" -> fixture("auth-me")
        "GET libraries" -> fixture("libraries")
        "POST books/query" -> books(call)
        "GET reading-history" -> history(call)
        "GET reading-timeline/days" -> """{"days":[]}"""
        "GET collections" -> "[]"
        "GET series/7/books" -> page(0, 2, listOf(count + 1, 1).joinToString { sampleCard(it) })
        "GET series" -> page(0, 1, """{"id":7,"coverBookIds":[${if (series) count + 1 else 1}]}""")
        "GET reading-progress" -> position(call)
        else -> perBook(call)
    }

    private fun position(call: OrbitCall): String {
        val id = call.query.substringAfter("bookId=").substringBefore('&').toInt()
        val row = if (id == 2 && further) """{"fileId":2,"percentage":85,"updatedAt":"$SAMPLE_NEWER"}""" else ""
        return """{"items":[$row]}"""
    }

    private fun perBook(call: OrbitCall): String? = when {
        further && call.route == "GET books/2/sessions" -> """{"total":1,"items":[{"id":35,"bookId":2,"bookFileId":2,
            "startedAt":"2026-03-02T09:59:30Z","endedAt":"$SAMPLE_NEWER","durationSeconds":30}]}"""
        further && call.route == "GET books/2/reading-attempts" ->
            """{"total":1,"items":[{"id":302,"bookId":2,"outcome":"completed","endedOn":"2026-03-02"}]}"""
        call.route.endsWith("/reading-attempts") -> fixture("reading-attempts-empty")
        call.route.endsWith("/sessions") -> """{"total":0,"items":[]}"""
        call.route.startsWith("GET books/") -> {
            if (fail || call.route == "GET books/$failAt") throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
            sampleCard(call.route.substringAfterLast('/').toInt())
        }
        else -> error(call.route)
    }
}
