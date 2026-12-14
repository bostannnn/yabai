package com.example.unifiedreader

import android.content.Context
import android.net.Uri
import androidx.compose.ui.graphics.ImageBitmap
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.feature.reader.comics.ComicPageImageSource
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewOptions
import java.io.File
import java.io.IOException
import java.io.OutputStream
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.ensureActive

private const val CoverPreviewMaxDimension = 1024
private const val CoverPreviewMaxPixels = 1_000_000

internal interface ComicArchiveCodec {
    val format: FormatType

    fun matchesFileName(fileName: String): Boolean

    suspend fun listEntries(
        context: Context,
        uri: Uri,
    ): List<String>

    suspend fun <T> readEntry(
        context: Context,
        uri: Uri,
        entryName: String,
        reader: ComicEntryReader<T>,
    ): T?

    suspend fun listImageEntries(
        context: Context,
        uri: Uri,
    ): List<String> = listEntries(
        context = context,
        uri = uri,
    ).filter(String::isImageEntryName).sortedWith(NaturalPageOrderComparator)

    // Legacy byte consumers are ComicInfo.xml and the two cover caches. Only covers can
    // be downsampled. Reader pages use readEntry directly to keep original bounds and detail.
    suspend fun readEntryBytes(context: Context, uri: Uri, entryName: String): ByteArray? =
        readEntry(context, uri, entryName, ComicEntryReader(
            bytes = { it },
            file = if (!entryName.isImageEntryName()) null else { file ->
                ComicPageImageSource(file).previewBytes(
                    ComicPagePreviewOptions(CoverPreviewMaxDimension, CoverPreviewMaxPixels),
                )
            },
        ))

    suspend fun decodePageImage(context: Context, uri: Uri, entryName: String): ImageBitmap? =
        readEntry(context, uri, entryName, ComicEntryReader(
            bytes = { ComicPageImageSource(it).image()?.image },
            file = { ComicPageImageSource(it).image()?.image },
        ))
}

// Keep small pages eligible for the shared byte cache. Never trust a size field as a write limit.
internal const val ComicEntryHeapLimit = 2 * 1024 * 1024

internal class ComicEntryReader<T>(
    val bytes: (ByteArray) -> T?,
    val file: ((File) -> T?)? = null,
) {
    fun extract(
        directory: File,
        size: Long,
        context: CoroutineContext,
        write: (OutputStream) -> Unit,
    ): T? {
        context.ensureActive()
        if (size in 0L..ComicEntryHeapLimit.toLong()) {
            val buffer = ByteArray(size.toInt())
            val output = CheckedEntryOutput(context, size) { source, offset, length, written ->
                source.copyInto(buffer, written.toInt(), offset, offset + length)
            }
            write(output)
            output.verifyComplete()
            return bytes(buffer)
        }
        return extractFile(directory, size, context, write)
    }

    private fun extractFile(
        directory: File,
        size: Long,
        context: CoroutineContext,
        write: (OutputStream) -> Unit,
    ): T? {
        val consume = file ?: return null
        val temp = File.createTempFile("comic-page-", ".tmp", directory)
        try {
            temp.outputStream().buffered().use { stream ->
                stream.writeComicEntry(context, size, write)
            }
            context.ensureActive()
            return consume(temp)
        } finally {
            temp.delete()
        }
    }

    fun cached(entry: File, context: CoroutineContext): T? {
        context.ensureActive()
        val size = entry.length()
        if (size > ComicEntryHeapLimit) return file?.invoke(entry)
        return entry.absoluteFile.parentFile?.let { directory ->
            extract(directory, size, context) { out -> entry.inputStream().use { it.copyTo(out) } }
        }
    }
}

internal fun OutputStream.writeComicEntry(
    context: CoroutineContext,
    size: Long,
    write: (OutputStream) -> Unit,
) {
    val output = CheckedEntryOutput(context, size) { source, offset, length, _ -> this.write(source, offset, length) }
    write(output)
    output.verifyComplete()
}

private class CheckedEntryOutput(
    private val context: CoroutineContext,
    private val size: Long,
    private val append: (ByteArray, Int, Int, Long) -> Unit,
) : OutputStream() {
    private var written = 0L
    private val single = ByteArray(1)

    override fun write(value: Int) {
        single[0] = value.toByte()
        write(single, 0, 1)
    }

    override fun write(source: ByteArray, offset: Int, length: Int) {
        context.ensureActive()
        if (size >= 0 && length > size - written) throw IOException("Comic entry exceeds its declared size")
        append(source, offset, length, written)
        written += length
    }

    fun verifyComplete() {
        context.ensureActive()
        if (size >= 0 && written != size) throw IOException("Incomplete comic entry")
    }
}
