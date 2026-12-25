package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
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
import androidx.compose.ui.graphics.toArgb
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
import androidx.compose.ui.unit.em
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
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.time.ZoneId

val LocalLibraryAmbientActive = staticCompositionLocalOf { true }

private const val PhoneJacketShare = 0.36f
private const val LargeReadingText = 1.3f

internal fun stackReadingJacket(width: Dp, fontScale: Float): Boolean =
    width < 252.dp || (fontScale > LargeReadingText && width < 300.dp * fontScale)

// Width after the card insets. Keep enough room for the title on narrow split screens.
internal fun readingJacketWidth(width: Dp, pane: Boolean): Dp =
    if (pane) (width - 176.dp).coerceIn(102.dp, 133.dp) else (width * PhoneJacketShare).coerceAtMost(124.dp)

internal fun generatedJacketSwatches(item: ReadableItem): AppCoverSwatches {
    val ink = libraryCoverPlaceholderSpec(item).palette.container.toArgb()
    return AppCoverSwatches(ink, ink, null)
}

private val UnreadCoverSwatches = Color.Black.toArgb().let { AppCoverSwatches(it, it, null) }

@Composable
private fun readingLight(
    item: ReadableItem,
    provider: (ReadableItem, LibraryCoverImageVariant) -> String?,
): AppCoverSwatches? {
    if (LocalLoopColors.current.highContrast) return null
    return key(item.id, LocalLibraryCoverGeneration.current) {
        val cover = rememberLibraryCoverSwatches(item, provider)
        when {
            cover.swatches != null -> cover.swatches
            // Silver until the cover is read. The drawn jacket's own ink would be another book's colour.
            cover.loading -> UnreadCoverSwatches
            else -> remember(item) { generatedJacketSwatches(item) }
        }
    }
}

@Composable
private fun readingHeadline(overline: String, lastReadAt: Long) = remember(overline, lastReadAt) {
    val day = libraryLastReadDay(lastReadAt, System.currentTimeMillis(), ZoneId.systemDefault())
    listOfNotNull(overline, day?.text).joinToString(" · ")
}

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
    val cover = readingLight(item, coverImageUrlProvider)
    val ink = if (colors.highContrast) colors.onBackground else LoopReadingInk
    val pane = LocalLibraryReadingPane.current
    val header = LocalHeader.current.takeUnless { pane }
    val anchor = if (header != null) readingAnchor(header, cover) else Modifier.clip(RoundedCornerShape(LoopLayout.readingPaneRadius))
    val headline = readingHeadline(overline, progress?.lastReadAtEpochMillis ?: 0L)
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
            if (header == null) LoopAmbientField(cover, Modifier.matchParentSize(), LocalLibraryAmbientActive.current, pane = pane)
            val inset = if (header == null) LoopLayout.readingTextInset else LoopLayout.readingLabelGap
            val top = if (header == null) AppLayout.inset else 0.dp
            val bottom = if (header == null) AppLayout.gridGap else LoopLayout.readingFooterInset
            BoxWithConstraints(Modifier.fillMaxWidth().padding(
                start = inset, end = inset, top = top, bottom = bottom,
            )) {
                val stack = stackReadingJacket(maxWidth, LocalDensity.current.fontScale)
                val compactSummary = !stack && maxWidth < 300.dp
                val jacket = Modifier.width(readingJacketWidth(maxWidth, pane)).aspectRatio(LibraryCoverAspectRatio)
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
                        Box(Modifier.padding(top = if (pane) LoopLayout.readingLabelGap else LoopLayout.readingJacketTop)) {
                            art()
                        }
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
        Modifier.fillMaxWidth().padding(top = TabletCommandTop, bottom = AppLayout.gridGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppSectionHeading(text = headline, prominent = true, modifier = Modifier.weight(1f))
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
    val pane = headline == null
    // At default scale the tablet's 20 + 228 + 16 dp fits the same height as a Large cover.
    // Longer copy and scaled text may grow the card without clipping its final row.
    Column(modifier.heightIn(min = if (pane) 228.dp else 224.dp), verticalArrangement = Arrangement.SpaceBetween) {
        Column {
            if (headline != null) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        headline, Modifier.weight(1f), color = ink, fontWeight = FontWeight.ExtraBold,
                        style = MaterialTheme.typography.labelLarge.copy(fontSize = 12.5.sp, lineHeight = 17.sp, letterSpacing = (-0.3).sp),
                    )
                    AppIconButton(onClick = details) {
                        Icon(AppIcons.MoreHoriz, contentDescription = "Details", tint = ink, modifier = Modifier.size(20.dp))
                    }
                }
            }
            ReadingTitle(item.libraryPrimaryText(), ink, compact, pane)
            val author = item.librarySecondaryText()
            val lines = libraryReadingCardLines(author, progress, footnote, tall = true)
            val titleGap = if (author == null) LoopLayout.readingLabelGap else LoopLayout.readingTitleAuthorGap
            Column(
                Modifier.padding(top = titleGap),
                verticalArrangement = Arrangement.spacedBy(LoopLayout.readingAuthorPlaceGap),
            ) {
                lines.forEachIndexed { index, line ->
                    val byline = index == 0 && author != null
                    Text(
                        line, color = ink, style = MaterialTheme.typography.bodyMedium.copy(
                            fontWeight = if (byline) FontWeight.ExtraBold else FontWeight.SemiBold,
                            fontSize = if (byline) 15.sp else 13.sp, lineHeight = if (byline) 21.sp else 18.sp,
                            letterSpacing = (-0.25).sp,
                        ),
                        maxLines = if (byline) 3 else 2, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
        ReadingPosition(progress, timeLeftMillis, ink)
    }
}

@Composable
private fun ReadingTitle(title: String, ink: Color, compact: Boolean, pane: Boolean) {
    val size = when {
        compact -> 32
        pane -> 36
        else -> 42
    }
    val titleHeight = if (pane) 109.dp else 87.dp
    // Fit within Loop’s title area at normal text sizes. Larger type may grow the card.
    val grow = LocalDensity.current.fontScale > 1f
    Box(Modifier.heightIn(min = titleHeight), contentAlignment = Alignment.CenterStart) {
        BasicText(
            text = title,
            modifier = if (grow) Modifier else Modifier.heightIn(max = titleHeight),
            style = MaterialTheme.typography.displaySmall.copy(
                color = ink, fontWeight = FontWeight.ExtraBold, fontSize = size.sp,
                lineHeight = 1.02.em, letterSpacing = (-0.04).em,
            ),
            autoSize = if (grow) null else TextAutoSize.StepBased(19.sp, size.sp, 1.sp),
            maxLines = if (grow) Int.MAX_VALUE else 4,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun ReadingPosition(progress: ItemProgressSummary?, timeLeftMillis: Long?, ink: Color) {
    val label = MaterialTheme.typography.labelLarge.copy(
        fontSize = 13.sp, lineHeight = 18.sp, fontWeight = FontWeight.Bold,
        fontFeatureSettings = "tnum", letterSpacing = (-0.3).sp,
    )
    Column(Modifier.padding(top = LoopLayout.readingLabelGap), verticalArrangement = Arrangement.spacedBy(LoopLayout.readingLabelGap)) {
        LoopProgress(progress?.fraction ?: 0f, ink = ink)
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(libraryReadingCardBarLabel(progress, null), color = ink, style = label)
            if (timeLeftMillis != null && progress != null) {
                Text(libraryReadingTimeLeftLabel(timeLeftMillis), color = ink, style = label)
            }
        }
    }
}
