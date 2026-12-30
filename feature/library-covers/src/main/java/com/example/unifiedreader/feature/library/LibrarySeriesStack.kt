package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.platform.LocalContext
import coil.compose.AsyncImagePainter
import coil.compose.rememberAsyncImagePainter
import com.example.unifiedreader.core.model.ReadableItem

/** Only the jackets the tile needs, so it never holds on to a whole series. */
data class LibrarySeriesStack(val front: ReadableItem, val behind: List<ReadableItem>)

/**
 * What a tile's picture may stay for while another one loads. The first stack arrives over the series' own cover, and
 * that one stays until the issue's cover is there. Another issue in front starts anew.
 */
class LibraryJacketIdentity(private val rootId: String) {
    private var first: String? = null

    fun of(frontId: String?): String {
        if (first == null) first = frontId
        return if (frontId == null || frontId == first) rootId else frontId
    }
}

internal val UnderCoverVariant = LibraryCoverImageVariant.ShelfPreview

@Composable
internal fun LibrarySeriesStack.frontCoverUrl(
    root: ReadableItem,
    variant: LibraryCoverImageVariant,
): String? {
    val generation = LocalLibraryCoverGeneration.current
    // A refresh can briefly lose the same issue's URL.
    var previous by remember(root.id, front.id, front.coverUrl, front.remoteFileId, front.remoteFileType, generation) {
        mutableStateOf<String?>(null)
    }
    val url = LocalBookCoverPolicy.current.cachedUrl(front, variant)?.takeIf(String::isNotBlank)
    if (url != null) SideEffect { previous = url }
    return url ?: previous
}

@Composable
internal fun LibrarySeriesStack.issuePainters(): List<Painter?> = behind.map { issue ->
    key(issue.id) {
        val url = LocalBookCoverPolicy.current.cachedUrl(issue, UnderCoverVariant)?.takeIf(String::isNotBlank)
        if (url == null) {
            null
        } else {
            val request = rememberLibraryCoverImageRequest(LocalContext.current, url, UnderCoverVariant)
            val painter = rememberAsyncImagePainter(request)
            (painter.state as? AsyncImagePainter.State.Success)?.painter
        }
    }
}
