package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appPressScale
import com.example.unifiedreader.ui.theme.UnifiedReaderDefaultPresentationTokens
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import java.time.ZoneId

/**
 * The card for the book being read, small, on a quiet box ([UnifiedReaderSemanticColors.surfaceCard]: one
 * step from the ground in every theme, never the cover's tint, which can land on the ground's own colour):
 * its cover and, as tall as the cover, an [overline]
 * ("Continue reading", with when it was last read) in the cover's accent, the title, the author and
 * where the reader is ([libraryReadingCardLines]; a [footnote] such as a reading order's "Then ..."
 * takes the place's spot), and the bar with the percentage and [timeLeftMillis] when the journal
 * knows the pace. A tap on the card continues the book ([onContinue], announced as
 * [continueLabel]); ••• opens its book page. On its own the card is
 * [LibraryReadingCardDefaults.height] tall; [tall] (beside the shelves, given their height) the cover
 * fills that height and the author and the place get a line each.
 */
@Composable
fun LibraryReadingCard(
    item: ReadableItem,
    progress: ItemProgressSummary?,
    overline: String,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    imageVariant: LibraryCoverImageVariant,
    onContinue: () -> Unit,
    modifier: Modifier = Modifier,
    continueLabel: String = "Continue",
    actionContext: LibraryItemActionContext = LibraryItemActionContext(),
    timeLeftMillis: Long? = null,
    footnote: String? = null,
    tall: Boolean = false,
) {
    val lastReadAt = progress?.lastReadAtEpochMillis ?: 0L
    val headline = remember(overline, lastReadAt) {
        val day = libraryLastReadDay(lastReadAt, nowMillis = System.currentTimeMillis(), zone = ZoneId.systemDefault())
        listOfNotNull(overline, day?.text).joinToString(" · ")
    }
    // A quiet box one step from the ground; the cover carries the colour.
    val scheme = MaterialTheme.colorScheme
    val colors = LibraryReadingCardColors(
        content = scheme.onSurface,
        track = scheme.onSurface.copy(alpha = LibraryReadingCardDefaults.trackAlpha),
        accent = scheme.primary,
    )
    val author = item.librarySecondaryText()
    val lines = remember(author, progress, footnote, tall) { libraryReadingCardLines(author, progress, footnote, tall) }

    val interactionSource = remember { MutableInteractionSource() }
    val source = remember(item.id) { BookJacket(item.id) }
    Box(
        modifier = modifier
            .appPressScale(interactionSource)
            .clip(RoundedCornerShape(LibraryReadingCardDefaults.cornerRadius))
            .background(UnifiedReaderThemeTokens.colors.surfaceCard)
            .clickable(
                interactionSource = interactionSource,
                indication = ripple(color = colors.content),
                onClickLabel = continueLabel,
                role = Role.Button,
                onClick = onContinue,
            ),
    ) {
        Row(
            modifier = Modifier
                .then(if (tall) Modifier.fillMaxHeight() else Modifier.height(LibraryReadingCardDefaults.height))
                .padding(LibraryReadingCardDefaults.padding),
            horizontalArrangement = Arrangement.spacedBy(LibraryReadingCardDefaults.coverGap),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxHeight()
                    .aspectRatio(LibraryCoverAspectRatio, matchHeightConstraintsFirst = true),
            ) {
                VisibleResolvedLibraryCover(
                    item = item,
                    coverImageUrlProvider = coverImageUrlProvider,
                    onCoverVisible = onCoverVisible,
                    imageVariant = imageVariant,
                    modifier = Modifier.fillMaxSize().then(source.modifier),
                    emptyCoverContent = {
                        LibraryCoverPlaceholder(item = item, reserveTopBadge = false, reserveBottomBadge = false)
                    },
                )
            }
            LibraryReadingCardText(
                title = item.libraryPrimaryText(),
                overline = headline,
                lines = lines,
                progress = progress,
                timeLeftMillis = timeLeftMillis,
                colors = colors,
                tall = tall,
                modifier = Modifier
                    .weight(1f)
                    .fillMaxHeight(),
            )
        }
        // In the card's top end corner: the 40 dp button draws the icon about 10 dp from both edges.
        AppIconButton(
            onClick = rememberBookDetails(source) { actionContext.onOpenItemPage(item) },
            modifier = Modifier.align(Alignment.TopEnd),
        ) {
            Icon(
                imageVector = AppIcons.MoreHoriz,
                contentDescription = "Details",
                tint = scheme.onSurfaceVariant,
                modifier = Modifier.size(20.dp),
            )
        }
    }
}

internal class LibraryReadingCardColors(
    val content: Color,
    /** The bar's track. */
    val track: Color,
    /** The overline and the bar's fill. */
    val accent: Color,
)

object LibraryReadingCardDefaults {
    val cornerRadius: Dp = UnifiedReaderDefaultPresentationTokens.cardCornerRadius
    val padding: Dp = AppLayout.inset
    /** The bar's track: the text colour this faint. */
    internal const val trackAlpha: Float = 0.14f

    /** On its own: an 80 dp cover inside the inset. */
    val height: Dp = 160.dp
    val coverGap: Dp = 16.dp

    /** The overline and the title keep this clear of the •••. */
    internal val menuClearance: Dp = 28.dp
}
