package com.example.unifiedreader.data.bookorbit

import io.ktor.client.call.body
import io.ktor.http.HttpMethod
import java.io.File

interface BookOrbitMediaApi {
    suspend fun getPageCount(fileId: Long): Int
    fun pageUrl(fileId: Long, index: Int): String
    suspend fun downloadThumbnail(bookId: Long): ByteArray
    fun thumbnailUrl(bookId: Long): String
    fun coverUrl(bookId: Long): String
    suspend fun download(fileId: Long, destination: File)
}

internal class MediaApi(private val http: BookOrbitHttp) : BookOrbitMediaApi {
    override suspend fun getPageCount(fileId: Long) = http.read<PageCountDto>("cbz/files/$fileId/pages").pageCount

    override fun pageUrl(fileId: Long, index: Int): String {
        require(index >= 0)
        return http.url("cbz/files/$fileId/pages/$index")
    }

    override suspend fun downloadThumbnail(bookId: Long): ByteArray =
        http.request("books/$bookId/thumbnail", HttpMethod.Get, null).body()

    override fun thumbnailUrl(bookId: Long) = http.url("books/$bookId/thumbnail")

    override fun coverUrl(bookId: Long) = http.url("books/$bookId/cover")

    override suspend fun download(fileId: Long, destination: File) = http.download(fileId, destination)
}
