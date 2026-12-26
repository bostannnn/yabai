package com.example.unifiedreader.feature.reader.pdf

import android.content.Context
import android.graphics.Bitmap
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.ui.platform.LocalContext
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.core.ReaderDocumentState
import com.example.unifiedreader.feature.reader.core.ReaderOpenFailure
import com.example.unifiedreader.feature.reader.core.ReaderOpenStatus
import com.example.unifiedreader.feature.reader.core.openingStep
import com.example.unifiedreader.feature.reader.core.readerFileMissingFailure
import com.example.unifiedreader.feature.reader.core.readerOpenFailureOf
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

@Composable
internal fun rememberPdfDocumentInfo(item: ReadableItem, document: ReaderDocumentState): State<PdfDocumentInfoState> {
    val context = LocalContext.current.applicationContext
    return key(item.id, document.cacheKey) {
        produceState<PdfDocumentInfoState>(PdfDocumentInfoState.Loading) {
            value = when (document) {
                ReaderDocumentState.Loading -> PdfDocumentInfoState.Loading
                is ReaderDocumentState.Failed -> PdfDocumentInfoState.Error(document.failure)
                is ReaderDocumentState.Ready -> withContext(Dispatchers.IO) {
                    inspectPdfDocument(context, item, document.uri)
                }
            }
        }
    }
}

/** Keep the last picture until its replacement arrives, but never carry it into another file. */
@Composable
internal fun rememberPdfPage(
    document: ReaderDocumentState,
    info: PdfDocumentInfoState,
    pageIndex: Int,
    longEdgePx: Int,
): State<PdfPageRenderState> {
    val context = LocalContext.current.applicationContext
    return key(document.cacheKey) {
        produceState<PdfPageRenderState>(PdfPageRenderState.Loading, pageIndex, info, longEdgePx) {
            if (document !is ReaderDocumentState.Ready || info !is PdfDocumentInfoState.Ready) {
                value = if (info is PdfDocumentInfoState.Error) PdfPageRenderState.Empty else PdfPageRenderState.Loading
                return@produceState
            }
            val result = withContext(Dispatchers.IO) {
                renderPdfPage(context, document.uri, pageIndex, longEdgePx)
            }
            val previous = value as? PdfPageRenderState.Ready
            if (result !is PdfPageRenderState.Error || previous?.pageIndex != pageIndex) value = result
        }
    }
}

private suspend fun inspectPdfDocument(
    context: Context,
    item: ReadableItem,
    documentUri: Uri,
): PdfDocumentInfoState = runSuspendCatching {
    context.contentResolver.openFileDescriptor(documentUri, "r")?.use { descriptor ->
        // The resolver already granted access. A password rejection here is a locked PDF,
        // unlike a SecurityException while acquiring the descriptor for a revoked URI.
        val renderer = try {
            PdfRenderer(descriptor)
        } catch (_: SecurityException) {
            return@use PdfDocumentInfoState.Error(ReaderOpenFailure.PdfUnreadable)
        }
        renderer.use {
            val pageCount = it.pageCount
            if (pageCount <= 0) {
                PdfDocumentInfoState.Error(ReaderOpenFailure.NoPdfPages)
            } else {
                PdfDocumentInfoState.Ready(pageCount = pageCount)
            }
        }
    } ?: PdfDocumentInfoState.Error(readerFileMissingFailure(item))
}.getOrElse { error ->
    // A file that can't be found is gone; one PdfRenderer refuses is damaged or locked.
    val failure = readerOpenFailureOf(error, item).takeUnless { it == ReaderOpenFailure.Unknown } ?: ReaderOpenFailure.PdfUnreadable
    PdfDocumentInfoState.Error(failure)
}

/** The page and the two thumbnail views use the same PDF colours and rasterisation. */
internal suspend fun renderPdfPage(
    context: Context,
    documentUri: Uri,
    pageIndex: Int,
    targetLongEdgePx: Int,
): PdfPageRenderState = runSuspendCatching {
    currentCoroutineContext().ensureActive()
    context.contentResolver.openFileDescriptor(documentUri, "r")?.use { descriptor ->
        PdfRenderer(descriptor).use { renderer ->
            if (renderer.pageCount <= 0) return@runSuspendCatching PdfPageRenderState.Error("This PDF has no pages.")
            val index = pageIndex.coerceIn(0, renderer.pageCount - 1)
            renderer.openPage(index).use { it.rasterise(index, targetLongEdgePx) }
        }
    } ?: PdfPageRenderState.Error("Unable to open this PDF.")
}.getOrElse { PdfPageRenderState.Error("Unable to open this PDF.") }

private suspend fun PdfRenderer.Page.rasterise(index: Int, longEdge: Int): PdfPageRenderState.Ready {
    currentCoroutineContext().ensureActive()
    val scale = longEdge.toFloat() / maxOf(width, height).coerceAtLeast(1)
    val bitmap = Bitmap.createBitmap(
        (width * scale).roundToInt().coerceAtLeast(1),
        (height * scale).roundToInt().coerceAtLeast(1),
        Bitmap.Config.ARGB_8888,
    )
    var wanted = false
    try {
        bitmap.eraseColor(android.graphics.Color.WHITE)
        render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
        currentCoroutineContext().ensureActive()
        wanted = true
    } finally {
        // A page you have already turned past gives its memory back at once.
        if (!wanted) bitmap.recycle()
    }
    return PdfPageRenderState.Ready(bitmap, index)
}

/** Until the first page is drawn: the opening; a document or first page that can't be read: why. */
internal fun pdfOpenStatus(
    info: PdfDocumentInfoState,
    document: ReaderDocumentState,
    page: PdfPageRenderState,
    firstPageShown: Boolean,
    item: ReadableItem,
): ReaderOpenStatus = when {
    info is PdfDocumentInfoState.Error -> ReaderOpenStatus.Failed(info.failure)
    firstPageShown -> ReaderOpenStatus.Open
    page is PdfPageRenderState.Error -> ReaderOpenStatus.Failed(ReaderOpenFailure.PdfUnreadable)
    else -> ReaderOpenStatus.Opening(document.openingStep(item))
}

internal sealed interface PdfDocumentInfoState {
    data object Loading : PdfDocumentInfoState
    data class Ready(val pageCount: Int) : PdfDocumentInfoState
    data class Error(val failure: ReaderOpenFailure) : PdfDocumentInfoState
}

internal sealed interface PdfPageRenderState {
    val cacheKey: String

    data object Empty : PdfPageRenderState {
        override val cacheKey: String = "empty"
    }

    data object Loading : PdfPageRenderState {
        override val cacheKey: String = "loading"
    }

    data class Ready(
        val bitmap: Bitmap,
        val pageIndex: Int,
    ) : PdfPageRenderState {
        override val cacheKey: String = "page:$pageIndex"
        val contentDescription: String = "PDF page ${pageIndex + 1}"
    }

    data class Error(val message: String) : PdfPageRenderState {
        override val cacheKey: String = "error:$message"
    }
}

internal fun pdfRenderLongEdgeBucket(requiredLongEdgePx: Int): Int = when {
    requiredLongEdgePx <= PDF_RENDER_LONG_EDGE_PX -> PDF_RENDER_LONG_EDGE_PX
    requiredLongEdgePx <= PDF_RENDER_MEDIUM_LONG_EDGE_PX -> PDF_RENDER_MEDIUM_LONG_EDGE_PX
    else -> PDF_RENDER_MAX_LONG_EDGE_PX
}

internal const val PDF_RENDER_LONG_EDGE_PX = 2200
private const val PDF_RENDER_MEDIUM_LONG_EDGE_PX = 3200
private const val PDF_RENDER_MAX_LONG_EDGE_PX = 4096
