package com.example.unifiedreader.data.bookorbit

import io.ktor.client.request.parameter
import io.ktor.http.HttpMethod
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

interface BookOrbitAnnotationsApi {
    suspend fun hub(trashed: Boolean): List<BookOrbitAnnotation>
    suspend fun restoreAnnotation(annotationId: Long): BookOrbitAnnotation
    suspend fun getAnnotations(bookId: Long, readerFileId: Long? = null): List<BookOrbitAnnotation>
    suspend fun createAnnotation(bookId: Long, annotation: BookOrbitAnnotation): BookOrbitAnnotation?
    suspend fun updateAnnotation(bookId: Long, annotationId: Long, changes: BookOrbitAnnotationEdit): BookOrbitAnnotation?
    suspend fun deleteAnnotation(bookId: Long, annotationId: Long)
    suspend fun getBookmarks(bookId: Long): List<BookOrbitBookmark>
    suspend fun createBookmark(bookId: Long, bookmark: BookOrbitBookmark): BookOrbitBookmark?
    suspend fun deleteBookmark(bookId: Long, bookmarkId: Long)
}

internal class AnnotationsApi(private val http: BookOrbitHttp) : BookOrbitAnnotationsApi {
    override suspend fun hub(trashed: Boolean) = http.annotationHub(trashed)

    override suspend fun restoreAnnotation(annotationId: Long) =
        http.read<AnnotationDto>("annotations/$annotationId/restore", HttpMethod.Post).toDomain().also { http.accepted() }

    override suspend fun getAnnotations(bookId: Long, readerFileId: Long?) =
        http.read<List<AnnotationDto>>("books/$bookId/annotations") {
            readerFileId?.let { parameter("readerFileId", it) }
        }.map { it.toDomain() }

    override suspend fun createAnnotation(bookId: Long, annotation: BookOrbitAnnotation) =
        http.writeAndRead<AnnotationDto>("books/$bookId/annotations", HttpMethod.Post, annotation.body())?.toDomain()

    override suspend fun updateAnnotation(bookId: Long, annotationId: Long, changes: BookOrbitAnnotationEdit) =
        http.writeAndRead<AnnotationDto>("books/$bookId/annotations/$annotationId", HttpMethod.Patch, changes.body())?.toDomain()

    override suspend fun deleteAnnotation(bookId: Long, annotationId: Long) =
        http.write("books/$bookId/annotations/$annotationId", HttpMethod.Delete)

    override suspend fun getBookmarks(bookId: Long) =
        http.read<List<BookmarkDto>>("books/$bookId/bookmarks").map { it.toDomain() }

    override suspend fun createBookmark(bookId: Long, bookmark: BookOrbitBookmark) =
        http.writeAndRead<BookmarkDto>("books/$bookId/bookmarks", HttpMethod.Post, bookmark.body())?.toDomain()

    override suspend fun deleteBookmark(bookId: Long, bookmarkId: Long) =
        http.write("books/$bookId/bookmarks/$bookmarkId", HttpMethod.Delete)
}

data class BookOrbitAnnotation(
    val id: Long? = null,
    val bookFileId: Long? = null,
    val cfi: String? = null,
    val page: Int? = null,
    val text: String? = null,
    val color: String? = null,
    val note: String? = null,
    val chapterTitle: String? = null,
    val bookId: Long? = null,
    val pageno: Int? = null,
    val style: String? = null,
    val origin: String? = null,
    val positionStatus: String? = null,
    val deletedAt: String? = null,
    val highlightedAt: String? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
)

data class BookOrbitBookmark(
    val id: Long? = null,
    val bookFileId: Long? = null,
    val cfi: String? = null,
    val page: Int? = null,
    val title: String? = null,
    val bookId: Long? = null,
    val clientId: String? = null,
    val note: String? = null,
    val origin: String? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
) {
    val pageIndex: Int? get() = page
}

data class BookOrbitAnnotationEdit(val note: String?, val color: String? = null)

private fun BookOrbitAnnotation.body() = buildJsonObject {
    require((cfi == null) != (page == null))
    put("bookFileId", requireNotNull(bookFileId))
    if (page != null) {
        putJsonObject("page") { put("page", page) }
        put("text", "")
        put("note", requireNotNull(note))
    } else {
        put("cfi", cfi)
        put("text", requireNotNull(text))
        color?.let { put("color", it) }
        note?.let { put("note", it) }
        chapterTitle?.let { put("chapterTitle", it) }
    }
}

private fun BookOrbitAnnotationEdit.body() = buildJsonObject {
    put("note", note)
    color?.let { put("color", it) }
}

private fun BookOrbitBookmark.body() = buildJsonObject {
    require((cfi == null) != (page == null))
    put("bookFileId", requireNotNull(bookFileId))
    put("title", requireNotNull(title))
    cfi?.let { put("cfi", it) }
    page?.let { put("page", it) }
}

@Serializable
internal data class AnnotationPageDto(val page: Int? = null)

@Serializable
internal data class AnnotationDto(
    val id: Long? = null,
    val jumpFileId: Long? = null,
    val cfi: String? = null,
    val page: AnnotationPageDto? = null,
    val text: String? = null,
    val color: String? = null,
    val note: String? = null,
    val chapterTitle: String? = null,
    val bookId: Long? = null,
    val pageno: Int? = null,
    val style: String? = null,
    val origin: String? = null,
    val positionStatus: String? = null,
    val deletedAt: String? = null,
    val highlightedAt: String? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
)

internal fun AnnotationDto.toDomain() = BookOrbitAnnotation(
    id = id,
    bookFileId = jumpFileId,
    cfi = cfi,
    page = page?.page,
    text = text,
    color = color,
    note = note,
    chapterTitle = chapterTitle,
    bookId = bookId,
    pageno = pageno,
    style = style,
    origin = origin,
    positionStatus = positionStatus,
    deletedAt = deletedAt,
    highlightedAt = highlightedAt,
    createdAt = createdAt,
    updatedAt = updatedAt,
)

@Serializable
internal data class BookmarkDto(
    val id: Long? = null,
    val bookFileId: Long? = null,
    val cfi: String? = null,
    val pageIndex: Int? = null,
    val title: String? = null,
    val bookId: Long? = null,
    val clientId: String? = null,
    val note: String? = null,
    val origin: String? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
)

internal fun BookmarkDto.toDomain() = BookOrbitBookmark(
    id = id,
    bookFileId = bookFileId,
    cfi = cfi,
    page = pageIndex,
    title = title,
    bookId = bookId,
    clientId = clientId,
    note = note,
    origin = origin,
    createdAt = createdAt,
    updatedAt = updatedAt,
)
