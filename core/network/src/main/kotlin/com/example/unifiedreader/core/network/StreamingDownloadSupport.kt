package com.example.unifiedreader.core.network

import io.ktor.client.statement.HttpResponse
import io.ktor.client.statement.HttpStatement
import io.ktor.client.statement.bodyAsChannel
import io.ktor.utils.io.readAvailable
import java.io.File
import kotlin.coroutines.coroutineContext

/** Ktor runs the response block in its own context. Capture the caller's listener before execute. */
suspend fun HttpStatement.downloadTo(
    destination: File,
    validate: suspend (HttpResponse) -> Unit,
) {
    val listener = coroutineContext[BodyProgress]
    execute { response ->
        validate(response)
        response.writeBodyTo(destination, listener)
    }
}

private suspend fun HttpResponse.writeBodyTo(destination: File, listener: BodyProgress?) {
    val progress = listener?.let { StreamCounter(it, expectedBytes()) }
    val channel = bodyAsChannel()
    val buffer = ByteArray(DEFAULT_DOWNLOAD_BUFFER_SIZE)
    destination.outputStream().use { output ->
        while (true) {
            val bytesRead = channel.readAvailable(buffer, 0, buffer.size)
            if (bytesRead == -1) break
            if (bytesRead > 0) {
                output.write(buffer, 0, bytesRead)
                progress?.advance(bytesRead)
            }
        }
    }
}

private const val DEFAULT_DOWNLOAD_BUFFER_SIZE = 8 * 1024

private fun HttpResponse.expectedBytes(): Long? =
    headers["Content-Length"]?.toLongOrNull()?.takeIf {
        it > 0 && headers["Transfer-Encoding"] == null && (headers["Content-Encoding"] ?: "identity").equals("identity", true)
    }
