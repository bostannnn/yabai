package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopAmbientField
import com.example.unifiedreader.ui.components.LoopReadingInk
import com.example.unifiedreader.ui.components.LoopProgress
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.time.ZoneId

val LocalLibraryAmbientActive = staticCompositionLocalOf { true }

private const val LargeReadingText = 1.3f

internal fun stackReadingJacket(width: Dp, fontScale: Float): Boolean =
    width < 252.dp || (fontScale > LargeReadingText && width < 300.dp * fontScale)

/** Home only. Series and list cards keep their compact reading controls. */
@Composable
fun LoopReadingCard(
    item: ReadableItem,
    progress: ItemProgressSummary?,
    overline: String,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    imageVariant: LibraryCoverImageVariant,
    onContinue: () -> Unit,
    actionContext: LibraryItemActionContext,
    timeLeftMillis: Long?,
    modifier: Modifier = Modifier,
    continueLabel: String = "Continue",
    footnote: String? = null,
) {
    val colors = LocalLoopColors.current
    val cover = if (colors.highContrast) null else key(item.id, LocalLibraryCoverGeneration.current) {
        rememberLibraryCoverSwatches(item, coverImageUrlProvider)
    }
    val ink = if (colors.highContrast) colors.onBackground else LoopReadingInk
    val pane = LocalLibraryReadingPane.current
    val header = LocalHeader.current.takeUnless { pane }
    val anchor = if (header != null) readingAnchor(header, cover) else Modifier.clip(RoundedCornerShape(AppLayout.sectionGap))
    val lastReadAt = progress?.lastReadAtEpochMillis ?: 0L
    val headline = remember(overline, lastReadAt) {
        val day = libraryLastReadDay(lastReadAt, System.currentTimeMillis(), ZoneId.systemDefault())
        listOfNotNull(overline, day?.text).joinToString(" · ")
    }
    val interaction = remember { MutableInteractionSource() }
    val source = remember(item.id) { BookJacket(item.id) }
    val openDetails = rememberBookDetails(source) { actionContext.onOpenItemPage(item) }
    Column(modifier) {
        if (pane) ReadingPaneHeading(headline, openDetails)
        // The tablet pane has its own heading above the resume action.
        Box(Modifier.then(anchor).testTag("library-reading-card").semantics { if (!pane) heading() }.clickable(
            interactionSource = interaction, indication = LocalIndication.current,
            onClickLabel = continueLabel, role = Role.Button, onClick = onContinue,
        )) {
            if (header == null) LoopAmbientField(cover, Modifier.matchParentSize(), LocalLibraryAmbientActive.current)
            val inset = if (header == null) AppLayout.inset else 0.dp
            BoxWithConstraints(Modifier.fillMaxWidth().padding(
                start = inset, end = inset, top = inset, bottom = AppLayout.gridGap,
            )) {
                val stack = stackReadingJacket(maxWidth, LocalDensity.current.fontScale)
                val compactSummary = !stack && maxWidth < 300.dp
                val jacket = Modifier.width((maxWidth * 0.36f).coerceAtMost(164.dp)).aspectRatio(LibraryCoverAspectRatio)
                val art = @Composable {
                    ReadingJacket(interaction, jacket) { artModifier ->
                        VisibleResolvedLibraryCover(
                            item = item, coverImageUrlProvider = coverImageUrlProvider, onCoverVisible = onCoverVisible,
                            // The adjacent summary already speaks the title for this button.
                            imageVariant = imageVariant, modifier = artModifier.then(source.modifier).clearAndSetSemantics {},
                        )
                    }
                }
                val details = @Composable { slot: Modifier ->
                    ReadingSummary(
                        item, if (pane) null else headline, progress, timeLeftMillis, footnote, ink, compactSummary, slot, openDetails,
                    )
                }
                if (stack) {
                    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                        art()
                        details(Modifier.fillMaxWidth())
                    }
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap), verticalAlignment = Alignment.Top) {
                        details(Modifier.weight(1f))
                        art()
                    }
                }
            }
        }
    }
}

@Composable
private fun ReadingPaneHeading(headline: String, onDetails: () -> Unit) {
    // Match the catalog header after its reserved top row, including the gap above the jackets.
    Row(
        Modifier.fillMaxWidth().padding(vertical = AppLayout.gridGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppSectionHeading(text = headline, modifier = Modifier.weight(1f))
        AppIconButton(onClick = onDetails) {
            Icon(AppIcons.MoreHoriz, contentDescription = "Details", tint = LocalLoopColors.current.muted)
        }
    }
}

@Composable
private fun ReadingSummary(
    item: ReadableItem,
    headline: String?,
    progress: ItemProgressSummary?,
    timeLeftMillis: Long?,
    footnote: String?,
    ink: Color,
    compact: Boolean,
    modifier: Modifier = Modifier,
    details: () -> Unit,
) {
    Column(modifier.heightIn(min = 168.dp), verticalArrangement = Arrangement.SpaceBetween) {
        if (headline != null) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    headline, Modifier.weight(1f), color = ink, fontWeight = FontWeight.Bold,
                    style = MaterialTheme.typography.labelSmall,
                )
                AppIconButton(onClick = details) {
                    Icon(AppIcons.MoreHoriz, contentDescription = "Details", tint = ink, modifier = Modifier.size(20.dp))
                }
            }
        }
        Text(
            item.libraryPrimaryText(), color = ink, fontWeight = FontWeight.ExtraBold,
            fontSize = if (compact) 32.sp else 40.sp, lineHeight = if (compact) 34.sp else 41.sp,
            letterSpacing = (-1).sp, maxLines = 4, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(bottom = AppLayout.headingGap),
        )
        Column {
            libraryReadingCardLines(item.librarySecondaryText(), progress, footnote, tall = true).forEach { line ->
                Text(
                    line, color = ink, style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Medium,
                    maxLines = 2, overflow = TextOverflow.Ellipsis,
                )
            }
        }
        Column(Modifier.padding(top = AppLayout.headingGap), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            LoopProgress(progress?.fraction ?: 0f, ink = ink)
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(libraryReadingCardBarLabel(progress, null), color = ink, style = MaterialTheme.typography.labelLarge)
                if (timeLeftMillis != null && progress != null) {
                    Text(libraryReadingTimeLeftLabel(timeLeftMillis), color = ink, style = MaterialTheme.typography.labelLarge)
                }
            }
        }
    }
}
