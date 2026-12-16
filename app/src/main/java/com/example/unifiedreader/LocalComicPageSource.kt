package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableDiagnostic
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableKind
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow

/** The pages of comics imported from this device. Their entries are read once at import and kept in the record. */
class LocalComicPageSource internal constructor(
    context: Context,
    comicArchiveCodecs: List<ComicArchiveCodec>,
    scope: CoroutineScope,
    previewStore: PersistentComicPagePreviewStore?,
    readerWorkCoordinator: ReaderWorkCoordinator,
    private val documents: LocalDocumentRepository,
) : ArchiveComicPageSource(
    context = context,
    comicArchiveCodecs = comicArchiveCodecs,
    scope = scope,
    previewStore = previewStore,
    readerWorkCoordinator = readerWorkCoordinator,
    archiveLabel = "imported",
) {
    // A cold reader can precede the catalog. Join the repository's serialized load
    // before publishing a one-shot page list or a terminal failure.
    override fun observePages(item: ReadableItem): Flow<List<ComicPageSpec>> = flow {
        if (documents.findRecord(item.id) == null) {
            // Startup and the diagnostic collector share the load. A subsequent successful
            // retry must still wake this collector after a transient repository error.
            documents.isHydratedFlow.first { it }
        }
        emit(getPages(item))
    }

    override fun pagesUnavailableDiagnostic(item: ReadableItem): ComicPagesUnavailableDiagnostic =
        if (!documents.isHydratedFlow.value || documents.findRecord(item.id)?.pageEntryNames?.isNotEmpty() == true) {
            ComicPagesUnavailableDiagnostic("Opening local comic", "Loading imported pages", ComicPagesUnavailableKind.Loading)
        } else {
            super.pagesUnavailableDiagnostic(item)
        }

    override fun observePagesUnavailableDiagnostic(item: ReadableItem): Flow<ComicPagesUnavailableDiagnostic> = flow {
        if (!documents.isHydratedFlow.value && documents.findRecord(item.id) == null) {
            val result = runSuspendCatching { documents.hydrate() }
            if (result.isFailure) {
                emit(super@LocalComicPageSource.pagesUnavailableDiagnostic(item))
                return@flow
            }
        }
        emit(pagesUnavailableDiagnostic(item))
    }

    override fun getPages(item: ReadableItem): List<ComicPageSpec> {
        val record = documents.findRecord(item.id) ?: return emptyList()
        return record.pageEntryNames.mapIndexed { index, entryName ->
            ComicPageSpec(
                id = entryName,
                pageIndex = index,
                contentDescription = "${item.libraryDisplayLabel()} page ${index + 1}",
            )
        }
    }

    override suspend fun recordFor(item: ReadableItem): LocalDocumentRecord? = documents.findRecord(item.id)

    override fun knownRecordFor(item: ReadableItem): LocalDocumentRecord? = documents.findRecord(item.id)

    /** [getPages] names each page by its entry. */
    override fun entryNameFor(record: LocalDocumentRecord, page: ComicPageSpec): String = page.id
}
