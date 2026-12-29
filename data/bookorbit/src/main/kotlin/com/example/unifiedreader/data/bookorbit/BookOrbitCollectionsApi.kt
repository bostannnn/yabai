package com.example.unifiedreader.data.bookorbit

import io.ktor.http.HttpMethod
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

interface BookOrbitCollectionsApi {
    suspend fun getCollections(): List<BookOrbitCollection>
    suspend fun getBooks(collectionId: Long, page: Int = 0, size: Int = LIST_PAGE_SIZE): BookOrbitPage<BookOrbitBook>
    suspend fun create(name: String, description: String? = null): BookOrbitCollection?
    suspend fun addBooks(collectionId: Long, bookIds: List<Long>)
    suspend fun removeBooks(collectionId: Long, bookIds: List<Long>)
    suspend fun delete(collectionId: Long)
}

internal class CollectionsApi(private val http: BookOrbitHttp) : BookOrbitCollectionsApi {
    override suspend fun getCollections() = http.read<List<CollectionDto>>("collections").map { it.toDomain() }

    override suspend fun getBooks(collectionId: Long, page: Int, size: Int) =
        http.bookPage("collections/$collectionId/books", page, size)

    override suspend fun create(name: String, description: String?): BookOrbitCollection? {
        val body = buildJsonObject {
            put("name", name)
            put("icon", "Library")
            description?.let { put("description", it) }
        }
        return http.writeAndRead<CollectionDto>("collections", HttpMethod.Post, body)?.toDomain()
    }

    override suspend fun addBooks(collectionId: Long, bookIds: List<Long>) =
        http.write("collections/$collectionId/books", HttpMethod.Post, booksBody(bookIds))

    override suspend fun removeBooks(collectionId: Long, bookIds: List<Long>) =
        http.write("collections/$collectionId/books", HttpMethod.Delete, booksBody(bookIds))

    override suspend fun delete(collectionId: Long) = http.write("collections/$collectionId", HttpMethod.Delete)

    private fun booksBody(ids: List<Long>) = buildJsonObject {
        put("bookIds", JsonArray(ids.map { JsonPrimitive(it) }))
    }
}

data class BookOrbitCollection(
    val id: Long? = null,
    val userId: Long? = null,
    val name: String? = null,
    val icon: String? = null,
    val description: String? = null,
    val isPublic: Boolean? = null,
    val isOwner: Boolean? = null,
    val displayOrder: Int? = null,
    val bookCount: Int? = null,
    val workCount: Int? = null,
    val coverAspectRatio: String? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
)

@Serializable
internal data class CollectionDto(
    val id: Long? = null,
    val userId: Long? = null,
    val name: String? = null,
    val icon: String? = null,
    val description: String? = null,
    val isPublic: Boolean? = null,
    val isOwner: Boolean? = null,
    val displayOrder: Int? = null,
    val bookCount: Int? = null,
    val workCount: Int? = null,
    val coverAspectRatio: String? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
)

internal fun CollectionDto.toDomain() = BookOrbitCollection(
    id = id,
    userId = userId,
    name = name,
    icon = icon,
    description = description,
    isPublic = isPublic,
    isOwner = isOwner,
    displayOrder = displayOrder,
    bookCount = bookCount,
    workCount = workCount,
    coverAspectRatio = coverAspectRatio,
    createdAt = createdAt,
    updatedAt = updatedAt,
)
