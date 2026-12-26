package com.example.unifiedreader.feature.reader.pdf

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.ReaderDocumentState
import com.example.unifiedreader.ui.components.LoopPageDefaults
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.util.LinkedHashMap
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext

private const val ThumbnailLongEdgePx = 420
private const val CacheEntries = 64
private const val ParallelRenders = 2
private const val UnknownAspect = 0.73f
private const val NarrowestAspect = 0.4f
private const val WidestAspect = 1.9f

internal typealias PdfPageThumbnails = PdfThumbnailCache<PdfPageRenderState.Ready>

/** The screen owns the pictures. Hiding the controls only cancels work for their tiles. */
@Composable
internal fun rememberPdfPageThumbnails(document: ReaderDocumentState): PdfPageThumbnails {
    val context = LocalContext.current.applicationContext
    val uri = (document as? ReaderDocumentState.Ready)?.uri
    val thumbnails = remember(uri, context) {
        PdfPageThumbnails(CacheEntries) { page ->
            if (uri == null) null else withContext(Dispatchers.IO) {
                renderPdfPage(context, uri, page, ThumbnailLongEdgePx) as? PdfPageRenderState.Ready
            }
        }
    }
    DisposableEffect(thumbnails) { onDispose { thumbnails.close() } }
    return thumbnails
}

/**
 * Access stays on the UI dispatcher. Only the render switches to IO.
 * The strip and picker can overlap during a transition. A second tile waits for the first,
 * and eviction drops just the cache reference so either view can still draw the picture.
 */
internal class PdfThumbnailCache<T : Any>(
    private val capacity: Int,
    private val render: suspend (Int) -> T?,
) {
    init {
        require(capacity > 0)
    }

    private val pictures = LinkedHashMap<Int, T>(capacity, 0.75f, true)
    private val permits = Semaphore(ParallelRenders)
    private val locks = Array(capacity) { Mutex() }
    private var closed = false

    operator fun get(index: Int): T? = pictures[index]

    suspend fun load(index: Int): T? = locks[index % capacity].withLock {
        if (closed) return@withLock null
        pictures[index]?.let { return@withLock it }
        permits.withPermit {
            currentCoroutineContext().ensureActive()
            if (closed) return@withPermit null
            val picture = render(index) ?: return@withPermit null
            currentCoroutineContext().ensureActive()
            if (closed) return@withPermit null
            pictures[index] = picture
            if (pictures.size > capacity) pictures.remove(pictures.keys.first())
            picture
        }
    }

    fun close() {
        closed = true
        pictures.clear()
    }
}

/** A grid cell has a fixed frame. Centre the actual page inside it without stretching the image. */
@Composable
internal fun PdfPageThumbnail(
    thumbnails: PdfPageThumbnails,
    index: Int,
    modifier: Modifier = Modifier,
) {
    var picture by remember(thumbnails, index) { mutableStateOf(thumbnails[index]) }
    LaunchedEffect(thumbnails, index) {
        if (picture == null) picture = thumbnails.load(index)
    }
    val bitmap = picture?.bitmap
    val opacity = animateFloatAsState(if (bitmap == null) 0f else 1f, AppMotion.effects(), label = "pdfThumbnail")
    val aspect = pdfThumbnailAspect(bitmap?.width ?: 0, bitmap?.height ?: 0)
    val colors = LocalLoopColors.current
    val shape = LoopPageDefaults.thumbShape
    Box(
        modifier.wrapContentSize().aspectRatio(aspect).clip(shape).background(colors.wash)
            .border(1.dp, colors.hair, shape),
    ) {
        picture?.let { page ->
            Image(
                bitmap = page.bitmap.asImageBitmap(),
                contentDescription = page.contentDescription,
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxSize().graphicsLayer { alpha = opacity.value },
            )
        }
    }
}

internal fun pdfThumbnailAspect(width: Int, height: Int): Float =
    if (width <= 0 || height <= 0) UnknownAspect else (width.toFloat() / height).coerceIn(NarrowestAspect, WidestAspect)
