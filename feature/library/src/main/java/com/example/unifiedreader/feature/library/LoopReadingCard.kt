package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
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
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopAmbientField
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.time.ZoneId

val LocalLibraryAmbientActive = staticCompositionLocalOf { true }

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
        rememberLibraryCoverColors(item, coverImageUrlProvider)
    }
    val ink = cover?.content ?: colors.onBackground
    val lastReadAt = progress?.lastReadAtEpochMillis ?: 0L
    val headline = remember(overline, lastReadAt) {
        val day = libraryLastReadDay(lastReadAt, System.currentTimeMillis(), ZoneId.systemDefault())
        listOfNotNull(overline, day?.text).joinToString(" · ")
    }
    Box(modifier.clip(RoundedCornerShape(AppLayout.sectionGap)).clickable(
        onClickLabel = continueLabel, role = Role.Button, onClick = onContinue,
    )) {
        LoopAmbientField(cover, Modifier.matchParentSize(), LocalLibraryAmbientActive.current)
        BoxWithConstraints(Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap)) {
            val stack = LocalDensity.current.fontScale > 1.3f || maxWidth < 252.dp
            val jacket = Modifier.width((maxWidth * 0.36f).coerceAtMost(164.dp)).aspectRatio(LibraryCoverAspectRatio)
            val art = @Composable {
                VisibleResolvedLibraryCover(
                    item = item, coverImageUrlProvider = coverImageUrlProvider, onCoverVisible = onCoverVisible,
                    imageVariant = imageVariant, modifier = jacket,
                )
            }
            val details = @Composable { slot: Modifier ->
                ReadingSummary(item, headline, progress, timeLeftMillis, footnote, ink, slot) { actionContext.onOpenItemPage(item) }
            }
            if (stack) {
                Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                    art()
                    details(Modifier.fillMaxWidth())
                }
            } else {
                Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap), verticalAlignment = Alignment.CenterVertically) {
                    details(Modifier.weight(1f))
                    art()
                }
            }
        }
    }
}

@Composable
private fun ReadingSummary(
    item: ReadableItem,
    headline: String,
    progress: ItemProgressSummary?,
    timeLeftMillis: Long?,
    footnote: String?,
    ink: Color,
    modifier: Modifier = Modifier,
    details: () -> Unit,
) {
    Column(modifier.heightIn(min = 168.dp), verticalArrangement = Arrangement.SpaceBetween) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(headline, Modifier.weight(1f), color = ink, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
            AppIconButton(onClick = details) {
                Icon(AppIcons.MoreHoriz, contentDescription = "Details", tint = ink, modifier = Modifier.size(20.dp))
            }
        }
        Text(
            item.libraryPrimaryText(), color = ink, fontWeight = FontWeight.ExtraBold,
            fontSize = 32.sp, lineHeight = 33.sp, letterSpacing = (-1).sp, maxLines = 4, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(bottom = AppLayout.headingGap),
        )
        Column {
            libraryReadingCardLines(item.librarySecondaryText(), progress, footnote, tall = true).forEach { line ->
                Text(line, color = ink, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
        Column(Modifier.padding(top = AppLayout.gridGap), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            LibraryReadingCardBar(
                progress?.fraction?.coerceIn(0f, 1f) ?: 0f, libraryReadingCardSegments(progress),
                LibraryReadingCardColors(ink, ink.copy(alpha = 0.2f), ink), Modifier.fillMaxWidth(),
            )
            Text(libraryReadingCardBarLabel(progress, timeLeftMillis), color = ink, style = MaterialTheme.typography.labelLarge)
        }
    }
}
