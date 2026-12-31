package com.example.unifiedreader.feature.library

import android.content.Context
import android.graphics.Bitmap
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.IntSize
import coil.request.CachePolicy
import coil.request.ImageRequest
import coil.size.Precision
import coil.size.Scale
import kotlin.math.ceil
import kotlin.math.max

enum class LibraryCoverImageVariant {
    Grid,
    GridLarge,
    GridExtraLarge,
    Detailed,
    ShelfPreview,
    ShelfRow,
}

@Composable
internal fun rememberLibraryCoverImageRequest(
    context: Context,
    imageUrl: String,
    variant: LibraryCoverImageVariant,
): ImageRequest {
    val density = LocalDensity.current.density
    val requestSize = libraryCoverImageRequestSize(variant, density)
    val decodePolicy = libraryCoverImageDecodePolicy(variant)
    return remember(context, imageUrl, requestSize, decodePolicy) {
        libraryCoverImageRequest(context, imageUrl, requestSize, decodePolicy)
    }
}

private val PaletteSize = IntSize(60, 90)

/** Sampling needs readable pixels and must not displace a displayed jacket from Coil's memory cache. */
internal fun libraryCoverPaletteRequest(context: Context, imageUrl: String): ImageRequest =
    libraryCoverImageRequest(
        context, imageUrl, PaletteSize,
        decodePolicy = LibraryCoverImageDecodePolicy(
            allowHardware = false,
            bitmapConfig = Bitmap.Config.ARGB_8888,
            precision = Precision.EXACT,
            memoryCachePolicy = CachePolicy.DISABLED,
        ),
    )

private fun libraryCoverImageRequest(
    context: Context,
    imageUrl: String,
    requestSize: IntSize,
    decodePolicy: LibraryCoverImageDecodePolicy,
): ImageRequest {
    val builder = ImageRequest.Builder(context)
        .data(imageUrl)
        .size(requestSize.width, requestSize.height)
        .precision(decodePolicy.precision)
        .scale(Scale.FILL)
        .allowHardware(decodePolicy.allowHardware)
    decodePolicy.bitmapConfig?.let(builder::bitmapConfig)
    decodePolicy.memoryCachePolicy?.let(builder::memoryCachePolicy)
    return builder.build()
}

internal fun libraryCoverImageRequestSize(
    variant: LibraryCoverImageVariant,
    density: Float = 1f,
): IntSize {
    val minimumSize = libraryCoverImageMinimumRequestSize(variant)
    val densitySize = libraryCoverImageLogicalSize(variant).scaleBy(density)
    return IntSize(
        width = max(minimumSize.width, densitySize.width),
        height = max(minimumSize.height, densitySize.height),
    )
}

private val ShelfMinimum = IntSize(320, 480)
private val GridMinimum = IntSize(480, 720)
private val LargeMinimum = IntSize(720, 1080)
private val DetailMinimum = IntSize(960, 1440)
private val ShelfLogical = IntSize(120, 180)
private val GridLogical = IntSize(160, 240)
private val LargeLogical = IntSize(180, 270)
private val ExtraLargeLogical = IntSize(240, 360)
private val DetailLogical = IntSize(320, 480)

private fun libraryCoverImageMinimumRequestSize(
    variant: LibraryCoverImageVariant,
): IntSize = when (variant) {
    LibraryCoverImageVariant.Grid -> GridMinimum
    LibraryCoverImageVariant.GridLarge -> LargeMinimum
    LibraryCoverImageVariant.GridExtraLarge -> DetailMinimum
    LibraryCoverImageVariant.Detailed -> DetailMinimum
    LibraryCoverImageVariant.ShelfPreview,
    LibraryCoverImageVariant.ShelfRow -> ShelfMinimum
}

private fun libraryCoverImageLogicalSize(
    variant: LibraryCoverImageVariant,
): IntSize = when (variant) {
    LibraryCoverImageVariant.Grid -> GridLogical
    LibraryCoverImageVariant.GridLarge -> LargeLogical
    LibraryCoverImageVariant.GridExtraLarge -> ExtraLargeLogical
    LibraryCoverImageVariant.Detailed -> DetailLogical
    LibraryCoverImageVariant.ShelfPreview,
    LibraryCoverImageVariant.ShelfRow -> ShelfLogical
}

private fun IntSize.scaleBy(
    density: Float,
): IntSize {
    val safeDensity = density.takeIf { it > 0f } ?: 1f
    return IntSize(
        width = ceil(width * safeDensity).toInt(),
        height = ceil(height * safeDensity).toInt(),
    )
}

internal data class LibraryCoverImageDecodePolicy(
    val allowHardware: Boolean,
    val bitmapConfig: Bitmap.Config?,
    val precision: Precision = Precision.INEXACT,
    val memoryCachePolicy: CachePolicy? = null,
)

internal fun libraryCoverImageDecodePolicy(
    variant: LibraryCoverImageVariant,
): LibraryCoverImageDecodePolicy = when (variant) {
    LibraryCoverImageVariant.Grid,
    LibraryCoverImageVariant.GridLarge,
    LibraryCoverImageVariant.GridExtraLarge -> LibraryCoverImageDecodePolicy(
        allowHardware = true,
        bitmapConfig = null,
    )
    LibraryCoverImageVariant.ShelfPreview,
    LibraryCoverImageVariant.ShelfRow -> LibraryCoverImageDecodePolicy(
        allowHardware = true,
        bitmapConfig = null,
    )
    LibraryCoverImageVariant.Detailed -> LibraryCoverImageDecodePolicy(
        allowHardware = true,
        bitmapConfig = null,
    )
}
