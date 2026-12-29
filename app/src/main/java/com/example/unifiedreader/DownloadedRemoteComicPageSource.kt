package com.example.unifiedreader

import android.content.Context
import android.net.Uri
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.feature.downloads.downloadDataSourceFor
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableDiagnostic
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableKind
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.plus
import kotlinx.coroutines.withContext
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import javax.inject.Inject
import kotlin.jvm.JvmSuppressWildcards

class DownloadedRemoteComicPageSource @Inject constructor(
    @param:ApplicationContext private val context: Context,
    private val remoteDownloadDataSources: List<@JvmSuppressWildcards RemoteItemDownloadDataSource>,
    private val archiveEntryCache: DownloadedRemoteComicArchiveEntryCache,
    cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher,
    previewStore: PersistentComicPagePreviewStore? = null,
    readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(),
    @ApplicationScope applicationScope: CoroutineScope,
    private val appDispatchers: AppDispatchers = AppDispatchers(),
    private val readableItemLookup: ReadableItemLookup? = null,
) : ArchiveComicPageSource(
    context = context,
    comicArchiveCodecs = defaultComicArchiveCodecs(context),
    scope = applicationScope + appDispatchers.io,
    previewStore = previewStore,
    readerWorkCoordinator = readerWorkCoordinator,
    archiveLabel = "downloaded",
) {
    private val entryCacheCoordinator = DownloadedRemoteComicEntryCacheCoordinator(archiveEntryCache)
    private val archiveDiagnosticsByItemId = ConcurrentHashMap<String, DownloadedComicArchiveDiagnostic>()
    private val archiveFormatByItemId = ConcurrentHashMap<String, FormatType>()

    init {
        cacheInvalidationDispatcher.register(::invalidateItemCaches)
        cacheInvalidationDispatcher.registerSource { source ->
            archiveEntryCache.itemIds().filter { remoteItemSourceType(it) == source }.forEach(::clearDownloadedItem)
        }
    }

    fun hasStoredDocument(item: ReadableItem): Boolean = storedDocumentUriFor(item) != null && item.format.isComicReaderFormat()

    override fun getPages(item: ReadableItem): List<ComicPageSpec> {
        val uri = storedDocumentUriFor(item)?.takeIf { item.format.isComicReaderFormat() } ?: return emptyList()
        val cachedEntryNames = archiveEntryCache.get(item.id, uri.toString()).orEmpty()
        return if (cachedEntryNames.isNotEmpty()) {
            cachedEntryNames.toComicPageSpecs(item)
        } else {
            List(item.pageCount?.coerceAtLeast(0) ?: 0) { index ->
                ComicPageSpec(
                    id = index.toString(),
                    pageIndex = index,
                    contentDescription = "${item.libraryDisplayLabel()} page ${index + 1}",
                )
            }
        }
    }

    override fun pagesUnavailableDiagnostic(
        item: ReadableItem,
    ): ComicPagesUnavailableDiagnostic {
        val unsupportedFormatMessage = if (!item.format.isComicReaderFormat()) {
            "Downloaded comic reader supports CBZ/CBR only."
        } else {
            null
        }
        val dataSource = remoteDownloadDataSources.downloadDataSourceFor(item)
        val storedUri = dataSource?.storedDocumentUri(item)
        val cachedEntryNames = storedUri?.let { archiveEntryCache.get(item.id, it.toString()) }
        val archiveDiagnostic = archiveDiagnosticsByItemId[item.id]
        val (title, kind) = when {
            unsupportedFormatMessage != null -> "Unsupported downloaded comic format" to ComicPagesUnavailableKind.Unsupported
            dataSource == null -> "No download data source for this comic" to ComicPagesUnavailableKind.NotConnected
            storedUri == null -> "Downloaded comic file was not found" to ComicPagesUnavailableKind.FileGone
            archiveDiagnostic?.allEntryCount == 0 -> "Downloaded comic archive has no entries" to ComicPagesUnavailableKind.NoPages
            cachedEntryNames != null && cachedEntryNames.isEmpty() ->
                "Downloaded comic archive has no readable pages" to ComicPagesUnavailableKind.NoPages
            item.pageCount == null -> "Downloaded comic pages are still being inspected" to ComicPagesUnavailableKind.Loading
            else -> "Downloaded comic pages are not ready" to ComicPagesUnavailableKind.Loading
        }
        val detail = buildString {
            append("itemId=${item.id}, source=${item.sourceType}, format=${item.format}")
            append(", remoteId=${item.remoteId.orEmpty()}, remoteFileId=${item.remoteFileId.orEmpty()}")
            append(", pageCount=${item.pageCount ?: "unknown"}")
            append(", storedUri=${storedUri?.toString().orEmpty()}")
            append(", cachedEntries=${cachedEntryNames?.size?.toString() ?: "not loaded"}")
            archiveDiagnostic?.let { diagnostic ->
                append(", fileBytes=${diagnostic.fileBytes ?: "unknown"}")
                append(", firstBytes=${diagnostic.firstBytesHex.orEmpty()}")
                append(", archiveEntries=${diagnostic.allEntryCount}")
                append(", imageEntries=${diagnostic.imageEntryCount}")
                if (diagnostic.firstEntryNames.isNotEmpty()) {
                    append(", firstEntries=${diagnostic.firstEntryNames.joinToString(separator = " / ")}")
                }
            }
            unsupportedFormatMessage?.let { message ->
                append(", reason=$message")
            }
        }
        return ComicPagesUnavailableDiagnostic(
            title = title,
            detail = detail,
            kind = kind,
        )
    }

    override fun observePages(item: ReadableItem): Flow<List<ComicPageSpec>> = flow {
        val initialPages = getPages(item)
        emit(initialPages)
        val resolvedPages = resolvedArchivePagesFor(item) ?: return@flow
        if (resolvedPages != initialPages) {
            emit(resolvedPages)
        }
    }.flowOn(appDispatchers.io)

    override fun observePagesUnavailableDiagnostic(
        item: ReadableItem,
    ): Flow<ComicPagesUnavailableDiagnostic> = flow {
        emit(pagesUnavailableDiagnostic(item))
        inspectArchiveForDiagnostics(item)
        archiveEntryNamesFor(item)
        emit(pagesUnavailableDiagnostic(item))
    }.flowOn(appDispatchers.io)

    override suspend fun recordFor(item: ReadableItem): LocalDocumentRecord? {
        val archive = archiveEntryNamesFor(item) ?: return null
        return localRecordForCachedEntries(item, archive.uri, archive.names)
    }

    override fun knownRecordFor(item: ReadableItem): LocalDocumentRecord? {
        val uri = storedDocumentUriFor(item)?.takeIf { item.format.isComicReaderFormat() } ?: return null
        val entryNames = archiveEntryCache.get(item.id, uri.toString()).orEmpty()
        return localRecordForCachedEntries(item, uri.toString(), entryNames)
    }

    /** Pages are numbered in the archive's page order, which the record keeps. */
    override fun entryNameFor(record: LocalDocumentRecord, page: ComicPageSpec): String? =
        record.pageEntryNames.getOrNull(page.pageIndex)

    private suspend fun resolvedArchivePagesFor(
        item: ReadableItem,
    ): List<ComicPageSpec>? = archiveEntryNamesFor(item)
        ?.names?.toComicPageSpecs(item)

    private suspend fun archiveEntryNamesFor(
        item: ReadableItem,
    ): DownloadedRemoteComicArchiveEntryCache.Entry? {
        var current = item
        return entryCacheCoordinator.entryNamesFor(item.id, currentUri = { retry ->
            // The repository derives the filename from the format and remote file ID.
            if (retry) current = readableItemLookup?.getItemById(item.id) ?: item
            storedDocumentUriFor(current)?.toString()
        }) { uri ->
            val resolvedArchive = resolveArchiveCodecAndEntries(item = current, uri = Uri.parse(uri))
                ?: return@entryNamesFor emptyList()
            archiveFormatByItemId[item.id] = resolvedArchive.codec.format
            resolvedArchive.imageEntries
        }
    }

    private suspend fun inspectArchiveForDiagnostics(
        item: ReadableItem,
    ) {
        val uri = storedDocumentUriFor(item) ?: return
        val firstBytes = readFirstBytes(uri, byteCount = 12)
        val resolvedArchive = resolveArchiveCodecAndEntries(item = item, uri = uri) ?: return
        archiveFormatByItemId[item.id] = resolvedArchive.codec.format
        archiveDiagnosticsByItemId[item.id] = DownloadedComicArchiveDiagnostic(
            fileBytes = uri.fileLengthOrNull(),
            firstBytesHex = firstBytes?.toHexString(),
            allEntryCount = resolvedArchive.allEntries.size,
            imageEntryCount = resolvedArchive.imageEntries.size,
            firstEntryNames = resolvedArchive.allEntries.take(5),
        )
    }

    private suspend fun resolveArchiveCodecAndEntries(
        item: ReadableItem,
        uri: Uri,
    ): ResolvedComicArchive? {
        val codecs = prioritizedCodecs(item)
        var firstResolvedArchive: ResolvedComicArchive? = null
        codecs.forEach { codec ->
            val allEntries = codec.listEntries(
                context = context,
                uri = uri,
            )
            val imageEntries = allEntries.filter(String::isImageEntryName).sortedWith(NaturalPageOrderComparator)
            val resolvedArchive = ResolvedComicArchive(
                codec = codec,
                allEntries = allEntries,
                imageEntries = imageEntries,
            )
            if (firstResolvedArchive == null) {
                firstResolvedArchive = resolvedArchive
            }
            if (imageEntries.isNotEmpty()) {
                return resolvedArchive
            }
        }
        return firstResolvedArchive
    }

    private fun prioritizedCodecs(
        item: ReadableItem,
    ): List<ComicArchiveCodec> {
        val preferredFormat = archiveFormatByItemId[item.id] ?: item.format
        val preferredCodec = comicArchiveCodecs.firstOrNull { codec -> codec.format == preferredFormat }
        return listOfNotNull(preferredCodec) + comicArchiveCodecs.filterNot { codec -> codec === preferredCodec }
    }

    private suspend fun readFirstBytes(
        uri: Uri,
        byteCount: Int,
    ): ByteArray? = withContext(appDispatchers.io) {
        runSuspendCatching {
            context.contentResolver.openInputStream(uri)?.use { input ->
                val buffer = ByteArray(byteCount)
                val bytesRead = input.read(buffer)
                if (bytesRead <= 0) {
                    ByteArray(0)
                } else {
                    buffer.copyOf(bytesRead)
                }
            }
        }.getOrNull()
    }

    private fun Uri.fileLengthOrNull(): Long? {
        if (scheme != "file") return null
        return path?.let(::File)?.takeIf(File::isFile)?.length()
    }

    private fun localRecordForCachedEntries(
        item: ReadableItem,
        uri: String,
        entryNames: List<String>,
    ): LocalDocumentRecord? {
        if (entryNames.isEmpty()) return null
        return LocalDocumentRecord(
            id = item.id,
            uri = uri,
            displayName = item.title,
            title = item.title,
            format = archiveFormatByItemId[item.id] ?: item.format,
            pageCount = entryNames.size,
            pageEntryNames = entryNames,
            coverUri = item.coverUrl,
            author = item.bookMetadata?.author,
            series = item.comicMetadata?.series,
            issueTitle = item.comicMetadata?.issueTitle,
            volume = item.comicMetadata?.volume,
            issueNumber = item.comicMetadata?.issueNumber,
            addedAtEpochMillis = item.addedAtEpochMillis ?: System.currentTimeMillis(),
        )
    }

    private fun storedDocumentUriFor(item: ReadableItem): Uri? = remoteDownloadDataSources.downloadDataSourceFor(item)
        ?.storedDocumentUri(item)

    private fun invalidateItemCaches(itemId: String) {
        clearDownloadedItem(itemId)
        ZipComicArchiveCodec.clearLocalArchiveCache(context)
        RarComicArchiveCodec.clearLocalArchiveCache(context)
    }

    private fun clearDownloadedItem(itemId: String) {
        entryCacheCoordinator.invalidate(itemId)
        archiveDiagnosticsByItemId.remove(itemId)
        archiveFormatByItemId.remove(itemId)
        clearItem(itemId)
    }
}

private data class ResolvedComicArchive(
    val codec: ComicArchiveCodec,
    val allEntries: List<String>,
    val imageEntries: List<String>,
)

private data class DownloadedComicArchiveDiagnostic(
    val fileBytes: Long?,
    val firstBytesHex: String?,
    val allEntryCount: Int,
    val imageEntryCount: Int,
    val firstEntryNames: List<String>,
)

private fun ByteArray.toHexString(): String = joinToString(separator = " ") { byte ->
    (byte.toInt() and 0xFF).toString(radix = 16).padStart(2, '0')
}

private fun List<String>.toComicPageSpecs(
    item: ReadableItem,
): List<ComicPageSpec> = mapIndexed { index, entryName ->
    ComicPageSpec(
        id = entryName,
        pageIndex = index,
        contentDescription = "${item.libraryDisplayLabel()} page ${index + 1}",
    )
}
