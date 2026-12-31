package com.example.unifiedreader.feature.library

import android.content.Context
import android.graphics.drawable.BitmapDrawable
import android.util.LruCache
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.platform.LocalContext
import coil.imageLoader
import coil.request.SuccessResult
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.toLowerHex
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.Hsl
import java.io.File
import java.security.MessageDigest
import kotlin.math.sqrt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** A cover's colours as far as they are known: none and still [loading], or none because there is no cover. */
data class LibraryCoverSwatches(val swatches: AppCoverSwatches?, val loading: Boolean = false)

/** The unmodified clusters. [onExtracted] measures fresh samples only, starting just before decode. */
@Composable
fun rememberCoverPalette(
    item: ReadableItem?,
    onExtracted: ((pixelCount: Int, startNanos: Long) -> Unit)? = null,
): LibraryCoverSwatches {
    val imageUrl = item?.let { LocalBookCoverPolicy.current.paletteSource(it) }?.takeIf(String::isNotBlank)
    val context = LocalContext.current.applicationContext
    // A palette already in memory is there on the first frame, so a known book never flashes.
    val known = CoverPaletteSampler.inMemory(imageUrl)
    val swatches by produceState(LibraryCoverSwatches(known, loading = known == null && imageUrl != null), imageUrl) {
        value = LibraryCoverSwatches(imageUrl?.let { url -> CoverPaletteSampler.swatches(context, url, onExtracted) })
    }
    return swatches
}

/**
 * Cover palettes, read once per cover from a small decode and kept in memory and in the app's
 * cache directory, next to Coil's copy of the cover.
 */
internal object CoverPaletteSampler {
    private val memory = LruCache<String, Entry>(MemoryEntries)

    /** What memory already knows about [imageUrl]'s cover, without loading anything. */
    fun inMemory(imageUrl: String?): AppCoverSwatches? = imageUrl?.let { memory.get(it)?.swatches }

    suspend fun swatches(
        context: Context,
        imageUrl: String,
        onExtracted: ((Int, Long) -> Unit)? = null,
    ): AppCoverSwatches? {
        memory.get(imageUrl)?.let { return it.swatches }
        val stored = withContext(Dispatchers.IO) { readStored(context, imageUrl) }
        return if (stored != null) {
            memory.put(imageUrl, stored)
            stored.swatches
        } else {
            extract(context, imageUrl, onExtracted)
        }
    }

    private suspend fun extract(
        context: Context,
        imageUrl: String,
        onExtracted: ((Int, Long) -> Unit)?,
    ): AppCoverSwatches? {
        val start = System.nanoTime()
        val pixels = decodeSmallCover(context, imageUrl) ?: return null
        val swatches = withContext(Dispatchers.Default) { coverSwatches(pixels) }
        onExtracted?.invoke(pixels.size, start)
        val entry = Entry(swatches)
        memory.put(imageUrl, entry)
        withContext(Dispatchers.IO) { writeStored(context, imageUrl, entry) }
        return swatches
    }

    /** About 60 × 90 pixels of the cover, through Coil so a cover already on disk is not fetched again. */
    private suspend fun decodeSmallCover(context: Context, imageUrl: String): IntArray? {
        val request = libraryCoverPaletteRequest(context, imageUrl)
        val bitmap = (context.imageLoader.execute(request) as? SuccessResult)
            ?.drawable
            ?.let { it as? BitmapDrawable }
            ?.bitmap
            ?: return null
        return IntArray(bitmap.width * bitmap.height).also { pixels ->
            bitmap.getPixels(pixels, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
        }
    }

    private fun storedFile(context: Context, imageUrl: String): File {
        val digest = MessageDigest.getInstance("SHA-1").digest(imageUrl.toByteArray())
        return File(File(context.cacheDir, StoreDirectory), digest.toLowerHex())
    }

    private fun readStored(context: Context, imageUrl: String): Entry? = runCatching {
        val file = storedFile(context, imageUrl)
        if (!file.exists()) return null
        val text = file.readText().trim()
        if (text == NoPalette) return Entry(null)
        val parts = text.split(',')
        Entry(
            AppCoverSwatches(
                ambient = parts[0].toLong(HexRadix).toInt(),
                ambientSecond = parts[1].toLong(HexRadix).toInt(),
                accent = parts.getOrNull(2)?.takeIf(String::isNotEmpty)?.toLong(HexRadix)?.toInt(),
            ),
        )
    }.getOrNull()

    private fun writeStored(context: Context, imageUrl: String, entry: Entry) {
        runCatching {
            val file = storedFile(context, imageUrl)
            file.parentFile?.mkdirs()
            val swatches = entry.swatches
            file.writeText(
                if (swatches == null) {
                    NoPalette
                } else {
                    listOf(swatches.ambient, swatches.ambientSecond, swatches.accent)
                        .joinToString(",") { value -> value?.let { Integer.toHexString(it) }.orEmpty() }
                },
            )
        }
    }

    /** Null [swatches] remembers a cover that has none, so it is not decoded again. */
    private class Entry(val swatches: AppCoverSwatches?)

    private const val MemoryEntries = 256
    private const val HexRadix = 16
    private const val StoreDirectory = "cover_palettes"
    private const val NoPalette = "none"
}

/**
 * A cover's swatches from its pixels: the colours grouped into clusters of near neighbours, the
 * two largest as the ambient pair, and as the accent the most saturated cluster among those neither
 * too dark nor too light (L 0.22 to 0.78), weighted by its share of the cover. Saturation counts
 * far more than area (squared against a fourth root), so a small coral sun beats a wide dull sky.
 * A cover with no colourful cluster gets no accent. Null when no pixel is opaque.
 */
internal fun coverSwatches(pixels: IntArray): AppCoverSwatches? {
    val counts = IntArray(BucketCount)
    val red = LongArray(BucketCount)
    val green = LongArray(BucketCount)
    val blue = LongArray(BucketCount)
    var total = 0
    for (pixel in pixels) {
        if ((pixel ushr AlphaShift) < OpaqueAlpha) continue
        val r = (pixel shr RedShift) and ChannelMask
        val g = (pixel shr GreenShift) and ChannelMask
        val b = pixel and ChannelMask
        val bucket = ((r shr BucketBits) shl BucketRedShift) or ((g shr BucketBits) shl BucketBits) or (b shr BucketBits)
        counts[bucket]++
        red[bucket] += r.toLong()
        green[bucket] += g.toLong()
        blue[bucket] += b.toLong()
        total++
    }
    if (total == 0) return null
    val clusters = mutableListOf<Cluster>()
    counts.indices
        .filter { counts[it] > 0 }
        .sortedByDescending { counts[it] }
        .forEach { bucket ->
            val count = counts[bucket]
            val r = (red[bucket] / count).toFloat()
            val g = (green[bucket] / count).toFloat()
            val b = (blue[bucket] / count).toFloat()
            val near = clusters.firstOrNull { it.distanceSquared(r, g, b) <= MergeDistanceSquared }
                ?: clusters.takeIf { it.size >= MaxClusters }?.minBy { it.distanceSquared(r, g, b) }
            if (near != null) near.add(r, g, b, count) else clusters += Cluster(r, g, b, count)
        }
    clusters.sortByDescending(Cluster::count)
    val ambient = clusters[0].argb()
    val ambientSecond = clusters.getOrNull(1)?.argb() ?: ambient
    val accent = clusters
        .filter { cluster -> cluster.count >= total * AccentMinShare }
        .map { cluster -> cluster to Hsl.of(cluster.argb()) }
        .filter { (_, hsl) -> hsl.l in AccentMinLightness..AccentMaxLightness && hsl.s >= AccentMinSaturation }
        .maxByOrNull { (cluster, hsl) -> hsl.s * hsl.s * sqrt(sqrt(cluster.count.toFloat() / total)) }
        ?.first
        ?.argb()
    return AppCoverSwatches(ambient = ambient, ambientSecond = ambientSecond, accent = accent)
}

private class Cluster(var r: Float, var g: Float, var b: Float, var count: Int) {
    fun add(r2: Float, g2: Float, b2: Float, count2: Int) {
        val sum = count + count2
        r = (r * count + r2 * count2) / sum
        g = (g * count + g2 * count2) / sum
        b = (b * count + b2 * count2) / sum
        count = sum
    }

    fun distanceSquared(r2: Float, g2: Float, b2: Float): Float =
        (r - r2) * (r - r2) + (g - g2) * (g - g2) + (b - b2) * (b - b2)

    fun argb(): Int = (ChannelMask shl AlphaShift) or
        (r.toInt().coerceIn(0, ChannelMask) shl RedShift) or
        (g.toInt().coerceIn(0, ChannelMask) shl GreenShift) or
        b.toInt().coerceIn(0, ChannelMask)
}

private const val ChannelMask = 0xFF
private const val AlphaShift = 24
private const val RedShift = 16
private const val GreenShift = 8
private const val BucketBits = 4
private const val BucketRedShift = 8
private const val BucketCount = 4096
private const val OpaqueAlpha = 128
private const val MaxClusters = 16
private const val MergeDistanceSquared = 40f * 40f
private const val AccentMinShare = 0.01f
private const val AccentMinLightness = 0.22f
private const val AccentMaxLightness = 0.78f
private const val AccentMinSaturation = 0.25f
