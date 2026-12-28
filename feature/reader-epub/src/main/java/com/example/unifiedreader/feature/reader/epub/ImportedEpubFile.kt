package com.example.unifiedreader.feature.reader.epub

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.io.InputStream
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

internal suspend fun prepareImportedEpubFile(
    context: Context,
    item: ReadableItem,
    documentUri: Uri,
): File = withContext(Dispatchers.IO) {
    val outputDirectory = File(context.cacheDir, "epub-imports").apply { mkdirs() }
    val outputFile = File(outputDirectory, "${item.id}.epub")
    val resolver = context.contentResolver
    cachedEpub(outputFile, { resolver.epubMetadata(documentUri) }) {
        resolver.openInputStream(documentUri) ?: throw FileNotFoundException("The EPUB file at $documentUri can't be read.")
    }
}

internal class EpubMetadata(length: Long?, modified: Long?) {
    val length = length?.takeIf { it >= 0 }
    val modified = modified?.takeIf { it > 0 }

    fun matches(file: File): Boolean {
        if ((length ?: 0L) <= 0L || modified == null) return false
        return file.isFile && file.length() == length && file.lastModified() == modified
    }
}

private fun ContentResolver.epubMetadata(uri: Uri): EpubMetadata? {
    if (uri.scheme == ContentResolver.SCHEME_FILE) {
        return uri.path?.let { File(it) }?.let { EpubMetadata(it.length(), it.lastModified()) }
    }
    val columns = arrayOf(OpenableColumns.SIZE, DocumentsContract.Document.COLUMN_LAST_MODIFIED)
    return runSuspendCatching {
        query(uri, columns, null, null, null)?.use { cursor ->
            if (!cursor.moveToFirst()) return@use null
            fun value(column: String): Long? = cursor.getColumnIndex(column)
                .takeIf { it >= 0 && !cursor.isNull(it) }?.let(cursor::getLong)
            EpubMetadata(value(OpenableColumns.SIZE), value(DocumentsContract.Document.COLUMN_LAST_MODIFIED))
        }
    }.getOrNull()
}

private class EpubCopyLock {
    val mutex = Mutex()
    var users = 0
}

private val copies = mutableMapOf<File, EpubCopyLock>()

internal suspend fun cachedEpub(
    file: File,
    metadata: () -> EpubMetadata?,
    open: suspend () -> InputStream,
): File {
    // Include waiters so a third open cannot create a new lock during handoff.
    val lock = synchronized(copies) { copies.getOrPut(file, ::EpubCopyLock).also { it.users++ } }
    try {
        return lock.mutex.withLock {
            val source = metadata()
            if (source?.matches(file) == true) return@withLock file
            val temp = File.createTempFile("epub-", ".tmp", file.parentFile)
            try {
                val copied = open().use { input -> input.copyEpubTo(temp) }
                val length = source?.length
                if (copied == 0L || (length != null && copied != length)) throw IOException("Incomplete EPUB copy")
                source?.modified?.let(temp::setLastModified)
                currentCoroutineContext().ensureActive()
                if (!temp.renameTo(file)) throw IOException("Could not replace the cached EPUB")
                file
            } finally {
                temp.delete()
            }
        }
    } finally {
        synchronized(copies) {
            lock.users--
            if (lock.users == 0) copies.remove(file)
        }
    }
}

private suspend fun InputStream.copyEpubTo(temp: File): Long = temp.outputStream().use { output ->
    val context = currentCoroutineContext()
    val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
    var copied = 0L
    while (true) {
        context.ensureActive()
        val count = read(buffer)
        if (count < 0) break
        output.write(buffer, 0, count)
        copied += count
    }
    copied
}
