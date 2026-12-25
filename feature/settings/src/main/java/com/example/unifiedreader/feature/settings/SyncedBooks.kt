package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.semantics.clearAndSetSemantics
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.navigation.SourceBookPreview
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun SyncedBooks(
    source: SourceType,
    catalog: List<ReadableItem>,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
) {
    val books = remember(source, catalog) { SourceBookPreview(source, catalog) }
    if (books.count == 0) return
    Column(
        Modifier.fillMaxWidth().padding(bottom = AppLayout.sectionGap),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        if (cover != null) {
            val jackets = books.sample.take(3)
            Row(
                Modifier.clearAndSetSemantics {},
                horizontalArrangement = Arrangement.spacedBy(-AppLayout.headingGap),
            ) {
                jackets.forEachIndexed { index, item ->
                    val angle = (index - jackets.lastIndex / 2f) * 7f
                    cover(item, Modifier.widthIn(max = LoopSettingsLayout.statementCoverWidth).aspectRatio(2f / 3f).rotate(angle))
                }
            }
        }
        Text(books.label, style = MaterialTheme.typography.titleMedium, color = LocalLoopColors.current.onBackground)
    }
}
