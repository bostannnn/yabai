package com.example.unifiedreader

import com.example.unifiedreader.core.model.moveReplacing
import com.example.unifiedreader.core.model.runSuspendCatching
import android.content.Context
import android.net.Uri
import androidx.annotation.VisibleForTesting
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.sha256Hex
import com.github.junrar.Archive
import com.github.junrar.rarfile.FileHeader
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.locks.ReentrantLock
import java.util.zip.ZipFile
import kotlin.concurrent.withLock

internal object ZipComicArchiveCodec : ComicArchiveCodec {
    override val format: FormatType = FormatType.CBZ

    override fun matchesFileName(fileName: String): Boolean = fileName.endsWith(".cbz", ignoreCase = true)

    override suspend fun listEntries(
        context: Context,
        uri: Uri,
    ): List<String> = runSuspendCatching {
        withContext(Dispatchers.IO) {
            val archiveFile = context.ensureReadableArchiveFile(
                uri = uri,
                cacheDirectoryName = ZIP_ARCHIVE_CACHE_DIRECTORY,
                suffix = if (matchesFileName(uri.toString())) "cbz" else "archive",
            )
            ZipFile(archiveFile).use { zipFile ->
                buildList {
                    val entries = zipFile.entries()
                    while (entries.hasMoreElements()) {
                        val entry = entries.nextElement()
                        if (!entry.isDirectory) {
                            add(entry.name)
                        }
                    }
                }
            }
        }
    }.getOrDefault(emptyList())

    override suspend fun <T> readEntry(
        context: Context,
        uri: Uri,
        entryName: String,
        reader: ComicEntryReader<T>,
    ): T? = runSuspendCatching {
        withContext(Dispatchers.IO) {
            val archiveFile = context.ensureReadableArchiveFile(
                uri = uri,
                cacheDirectoryName = ZIP_ARCHIVE_CACHE_DIRECTORY,
                suffix = if (matchesFileName(uri.toString())) "cbz" else "archive",
            )
            ZipFile(archiveFile).use { zipFile ->
                val entry = zipFile.getEntry(entryName)
                    ?.takeUnless { it.isDirectory }
                    ?: return@withContext null
                reader.extract(context.cacheDir, entry.size, coroutineContext) { output ->
                    zipFile.getInputStream(entry).use { it.copyTo(output) }
                }
            }
        }
    }.getOrNull()

    fun clearLocalArchiveCache(
        context: Context,
    ) {
        context.clearArchiveCache(ZIP_ARCHIVE_CACHE_DIRECTORY)
    }
}

internal class RarComicArchiveCodec(
    private val context: Context,
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
) : ComicArchiveCodec {
    override val format: FormatType = FormatType.CBR

    override fun matchesFileName(fileName: String): Boolean = fileName.endsWith(".cbr", ignoreCase = true)

    override suspend fun listEntries(
        context: Context,
        uri: Uri,
    ): List<String> = runSuspendCatching {
        withContext(ioDispatcher) {
            readArchiveHeaders(uri)
                .map(::archiveEntryName)
        }
    }.getOrDefault(emptyList())

    override suspend fun <T> readEntry(
        context: Context,
        uri: Uri,
        entryName: String,
        reader: ComicEntryReader<T>,
    ): T? = runSuspendCatching {
        withContext(ioDispatcher) {
            val archiveFile = ensureLocalArchiveFile(uri)
            val archive = Archive(archiveFile)
            try {
                val matchingHeader = archive.fileHeaders.firstOrNull { header ->
                    !header.isDirectory && archiveEntryName(header) == entryName
                } ?: return@withContext null
                val size = matchingHeader.fullUnpackSize
                if (size !in 0L..ComicEntryHeapLimit.toLong() && reader.file == null) return@withContext null
                if (matchingHeader.isSolid) {
                    return@withContext withSolidArchiveEntry(
                        extractionDirectory = solidExtractionDirectory(archiveFile),
                        entryName = entryName,
                        consume = { reader.cached(it, coroutineContext) },
                    ) { output ->
                        archive.fileHeaders.filterNot(FileHeader::isDirectory).forEach { header ->
                            coroutineContext.ensureActive()
                            output(archiveEntryName(header)).use { stream ->
                                stream.writeComicEntry(coroutineContext, header.fullUnpackSize) {
                                    archive.extractFile(header, it)
                                }
                            }
                        }
                    }
                }
                reader.extract(context.cacheDir, size, coroutineContext) { archive.extractFile(matchingHeader, it) }
            } finally {
                archive.close()
            }
        }
    }.getOrNull()

    private suspend fun readArchiveHeaders(
        uri: Uri,
    ): List<FileHeader> = withContext(ioDispatcher) {
        val archiveFile = ensureLocalArchiveFile(uri)
        val archive = Archive(archiveFile)
        try {
            archive.fileHeaders.filterNot { it.isDirectory }
        } finally {
            archive.close()
        }
    }

    private suspend fun ensureLocalArchiveFile(
        uri: Uri,
    ): File = context.ensureReadableArchiveFile(
        uri = uri,
        cacheDirectoryName = RAR_ARCHIVE_CACHE_DIRECTORY,
        suffix = if (matchesFileName(uri.toString())) "cbr" else "archive",
    )

    private fun archiveEntryName(
        header: FileHeader,
    ): String = header.fileName?.takeIf { it.isNotBlank() }
        ?: header.fileNameString

    // Keyed by the archive file and its size and modification time, so a replaced file re-extracts.
    private fun solidExtractionDirectory(
        archiveFile: File,
    ): File = File(
        File(context.cacheDir, RAR_SOLID_EXTRACTION_CACHE_DIRECTORY),
        "${archiveFile.absolutePath}:${archiveFile.length()}:${archiveFile.lastModified()}".sha256Hex(),
    )

    companion object {
        fun clearLocalArchiveCache(
            context: Context,
        ) {
            context.clearArchiveCache(RAR_ARCHIVE_CACHE_DIRECTORY)
            context.clearArchiveCache(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
        }
    }
}

/**
 * Solid RAR archives compress their files as one stream, so a file decodes only after every file
 * before it, through the same junrar `Archive`; extracting one page from a fresh `Archive` fails its
 * CRC check. The first read of a solid file extracts the whole archive once, in order, into
 * [extractionDirectory] ([extractAll] hands each file's name and gets the stream to write it to);
 * later reads, in any order, come from there. Only the most recent extractions are kept.
 */
internal fun <T> withSolidArchiveEntry(
    extractionDirectory: File,
    entryName: String,
    consume: (File) -> T?,
    extractAll: (output: (entryName: String) -> java.io.OutputStream) -> Unit,
): T? {
    val cacheRoot = extractionDirectory.parentFile ?: return null
    return archiveCacheLockFor(cacheRoot).withLock {
        val completeMarker = File(extractionDirectory, SOLID_EXTRACTION_COMPLETE_MARKER)
        if (!completeMarker.exists()) {
            extractionDirectory.deleteRecursively()
            try {
                extractionDirectory.mkdirs()
                extractAll { name -> File(extractionDirectory, name.sha256Hex()).outputStream().buffered() }
                check(completeMarker.createNewFile())
            } finally {
                if (!completeMarker.exists()) extractionDirectory.deleteRecursively()
            }
            cacheRoot.listFiles { file -> file.isDirectory && file != extractionDirectory }
                ?.sortedByDescending(File::lastModified)
                ?.drop(KEPT_SOLID_EXTRACTIONS - 1)
                ?.forEach(File::deleteRecursively)
        }
        extractionDirectory.setLastModified(System.currentTimeMillis())
        File(extractionDirectory, entryName.sha256Hex()).takeIf(File::isFile)?.let(consume)
    }
}

private val archiveCacheLocks = ConcurrentHashMap<String, ReentrantLock>()

private suspend fun Context.ensureReadableArchiveFile(
    uri: Uri,
    cacheDirectoryName: String,
    suffix: String,
): File = withContext(Dispatchers.IO) {
    uri.directFileOrNull()?.let { file -> return@withContext file }
    val cacheDirectory = File(cacheDir, cacheDirectoryName).apply {
        mkdirs()
    }
    val localFile = File(
        cacheDirectory,
        "${uri.archiveCacheKey()}.$suffix",
    )
    val signatureFile = File(cacheDirectory, "${localFile.name}.sig")
    val currentSignature = contentResolver.queryArchiveSignature(uri)
    if (!shouldRefreshArchiveCache(
            localFile = localFile,
            signatureFile = signatureFile,
            currentSignature = currentSignature,
            nowEpochMillis = System.currentTimeMillis(),
        )
    ) {
        return@withContext localFile
    }

    archiveCacheLockFor(cacheDirectory).withLock {
        val lockedCurrentSignature = contentResolver.queryArchiveSignature(uri)
        if (!shouldRefreshArchiveCache(
                localFile = localFile,
                signatureFile = signatureFile,
                currentSignature = lockedCurrentSignature,
                nowEpochMillis = System.currentTimeMillis(),
            )
        ) {
            return@withLock localFile
        }

        refreshArchiveCacheFile(
            jobContext = coroutineContext,
            uri = uri,
            localFile = localFile,
            signatureFile = signatureFile,
            currentSignature = lockedCurrentSignature,
        )
        localFile
    }
}

private fun Context.clearArchiveCache(
    cacheDirectoryName: String,
) {
    val cacheDirectory = File(cacheDir, cacheDirectoryName)
    archiveCacheLockFor(cacheDirectory).withLock {
        cacheDirectory.deleteRecursively()
    }
}

private fun archiveCacheLockFor(
    cacheDirectory: File,
): ReentrantLock = archiveCacheLocks.computeIfAbsent(cacheDirectory.absolutePath) {
    ReentrantLock()
}

private fun shouldRefreshArchiveCache(
    localFile: File,
    signatureFile: File,
    currentSignature: String,
    nowEpochMillis: Long,
): Boolean {
    val cachedSignature = signatureFile.takeIf(File::exists)
        ?.let { file -> runCatching { file.readText() }.getOrNull() }
    return shouldRefreshArchiveCache(
        localFileExists = localFile.exists(),
        localFileLength = localFile.length(),
        currentSignature = currentSignature,
        cachedSignature = cachedSignature,
        localFileLastModified = localFile.lastModified(),
        nowEpochMillis = nowEpochMillis,
    )
}

private fun Context.refreshArchiveCacheFile(
    jobContext: kotlin.coroutines.CoroutineContext,
    uri: Uri,
    localFile: File,
    signatureFile: File,
    currentSignature: String,
) {
    val cacheDirectory = localFile.parentFile ?: return
    var tempFile: File? = null
    try {
        val refreshedFile = File.createTempFile("${localFile.name}.", ".tmp", cacheDirectory)
        tempFile = refreshedFile
        val refreshed = contentResolver.openInputStream(uri)?.use { input ->
            refreshedFile.outputStream().use { output ->
                output.writeComicEntry(jobContext, -1) { input.copyTo(it) }
            }
            refreshedFile.length() > 0L
        } ?: false
        if (!refreshed) {
            return
        }
        refreshedFile.moveReplacing(localFile)
        runCatching {
            signatureFile.writeTextAtomically(currentSignature)
        }
    } catch (exception: Exception) {
        if (exception is CancellationException) throw exception
        if (localFile.hasReadableContent()) return
        throw exception
    } finally {
        tempFile?.delete()
    }
}

private fun Uri.directFileOrNull(): File? {
    if (scheme != "file") return null
    return path
        ?.let(::File)
        ?.takeIf(File::isFile)
}

private fun Uri.archiveCacheKey(): String = toString().sha256Hex()

private fun File.hasReadableContent(): Boolean = exists() && length() > 0L

private fun File.writeTextAtomically(
    text: String,
) {
    val targetDirectory = parentFile ?: return writeText(text)
    targetDirectory.mkdirs()
    val tempFile = File.createTempFile("$name.", ".tmp", targetDirectory)
    try {
        tempFile.writeText(text)
        tempFile.moveReplacing(this)
    } finally {
        tempFile.delete()
    }
}

private fun shouldRefreshArchiveCache(
    localFileExists: Boolean,
    localFileLength: Long,
    currentSignature: String,
    cachedSignature: String?,
    localFileLastModified: Long,
    nowEpochMillis: Long,
): Boolean {
    val unknownSignatureExpired = currentSignature == UNKNOWN_ARCHIVE_SIGNATURE &&
        (!localFileExists || nowEpochMillis - localFileLastModified >= UNKNOWN_SIGNATURE_CACHE_TTL_MS)
    return !localFileExists ||
        localFileLength == 0L ||
        unknownSignatureExpired ||
        currentSignature != cachedSignature
}

private const val UNKNOWN_SIGNATURE_CACHE_TTL_MS = 60_000L
private const val ZIP_ARCHIVE_CACHE_DIRECTORY = "comic-zip-archives"
private const val RAR_ARCHIVE_CACHE_DIRECTORY = "comic-archives"
private const val RAR_SOLID_EXTRACTION_CACHE_DIRECTORY = "comic-archives-solid"
private const val SOLID_EXTRACTION_COMPLETE_MARKER = ".complete"
private const val KEPT_SOLID_EXTRACTIONS = 2

@VisibleForTesting(otherwise = VisibleForTesting.NONE)
internal object ComicArchiveCodecsTestAccess {
    fun zipArchiveCacheDirectory(
        context: Context,
    ): File = File(context.cacheDir, ZIP_ARCHIVE_CACHE_DIRECTORY)

    fun shouldRefreshArchiveCache(
        localFileExists: Boolean,
        localFileLength: Long,
        currentSignature: String,
        cachedSignature: String?,
        localFileLastModified: Long,
        nowEpochMillis: Long,
    ): Boolean = com.example.unifiedreader.shouldRefreshArchiveCache(
        localFileExists = localFileExists,
        localFileLength = localFileLength,
        currentSignature = currentSignature,
        cachedSignature = cachedSignature,
        localFileLastModified = localFileLastModified,
        nowEpochMillis = nowEpochMillis,
    )
}
