package com.example.unifiedreader.feature.reader.epub

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.sha256
import com.example.unifiedreader.core.model.toLowerHex
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationStore
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.annotations.HighlightProjection
import org.readium.r2.shared.publication.Link
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.publication.Publication

@Composable
internal fun BindHighlightLocators(highlights: EpubHighlights?, publication: Publication, progress: EpubBookProgress) {
    DisposableEffect(highlights, publication, progress) {
        highlights?.locators?.value = EpubHighlightLocators(publication, progress)
        onDispose { highlights?.locators?.value = null }
    }
}

internal fun Locator.atQuote(quote: CfiQuote, index: Int, progress: EpubBookProgress, count: Int): Locator =
    withContinuousProgression(quote.share, index, progress, count).copy(
        text = Locator.Text(before = quote.before, highlight = quote.highlight, after = quote.after),
    )

internal fun HighlightPassage.locateQuote(file: String, resolve: () -> Locator?): HighlightPassage {
    if (resolvedFile == file) return this
    val locator = resolve()
    return copy(
        locatorJson = locator?.toJSON()?.toString().orEmpty(),
        progression = locator?.locations?.totalProgression ?: 0.0,
        resolvedFile = file,
    )
}

internal fun Annotation.withoutUncheckedLocator(): Annotation {
    val captured = remoteId == null && (item.owner == null || passage.cfi.isNullOrBlank())
    val sameFile = item.owner == null || passage.fileId == item.fileId
    return if (item.sourceType != SourceType.BOOKORBIT || captured && sameFile) this
    else copy(passage = passage.copy(locatorJson = ""))
}

private fun Annotation.readerCfi(projected: Map<String, HighlightProjection>): String? {
    val opened = item.fileId ?: return null
    val position = projected[remoteId]
    return when {
        passage.fileId == opened -> passage.cfi
        position == null || position.file != opened -> null
        position.originalFile == passage.fileId && position.originalCfi == passage.cfi -> position.cfi
        else -> null
    }
}

private data class ReaderRange(val mark: Annotation, val range: CfiRange, val cfi: String) {
    fun cacheKey(file: String) = "$file:${mark.item.fileId}:${cfi.sha256Hex()}"
}

// Only digests live as long as the publication. Release each chapter before reading the next.
internal class EpubHighlightLocators(
    private val publication: Publication,
    private val progress: EpubBookProgress,
    private val read: suspend (Link) -> ByteArray? = { publication.get(it)?.read()?.getOrNull() },
) {
    private val checked = mutableMapOf<Int, String>()

    suspend fun locate(
        marks: List<Annotation>, store: AnnotationStore?, projected: Map<String, HighlightProjection>,
    ): List<Annotation> {
        val placed = mutableMapOf<Annotation, HighlightPassage>()
        val ranges = marks.filter { it.item.sourceType == SourceType.BOOKORBIT && it.passage.drawable }.mapNotNull { mark ->
            val cfi = mark.readerCfi(projected) ?: return@mapNotNull null
            parseCfiRange(cfi)?.let { ReaderRange(mark, it, cfi) }
        }
        for ((ordinal, group) in ranges.groupBy { it.range.ordinal }) {
            val result = runSuspendCatching { chapter(ordinal, group) }.getOrNull() ?: continue
            placed.putAll(result)
        }
        val changed = placed.filter { (mark, passage) -> mark.passage != passage }
        if (changed.isNotEmpty()) runSuspendCatching { store?.cache(changed) }
        return marks.map { mark ->
            placed[mark]?.let { mark.copy(passage = it) } ?: mark.withoutUncheckedLocator()
        }
    }

    private suspend fun chapter(
        ordinal: Int, group: List<ReaderRange>,
    ): List<Pair<Annotation, HighlightPassage>> {
        val cached = checked[ordinal]
        if (cached != null && group.all { it.mark.passage.resolvedFile == it.cacheKey(cached) }) {
            return group.map { it.mark to it.mark.passage }
        }
        val order = publication.readingOrder
        val index = order.indexOfFirst { epubResourcePath(it.url().toString())?.let(progress.spineOrdinals::get) == ordinal }
        val link = checkNotNull(order.getOrNull(index))
        val base = checkNotNull(publication.locatorFromLink(link))
        val bytes = checkNotNull(read(link))
        val file = "${base.href}:$index:${order.size}:${progress.pageCount}:${bytes.sha256().toLowerHex()}"
        checked[ordinal] = file
        val parsed by lazy { CfiChapter.parse(bytes.decodeToString(throwOnInvalidSequence = true)) }
        return group.map { entry ->
            val mark = entry.mark
            mark to mark.passage.locateQuote(entry.cacheKey(file)) {
                parsed?.resolve(entry.range, mark.passage.text)?.let { base.atQuote(it, index, progress, order.size) }
            }
        }
    }
}
