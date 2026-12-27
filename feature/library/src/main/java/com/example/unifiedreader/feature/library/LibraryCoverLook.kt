package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.LoopCoverScale
import com.example.unifiedreader.ui.components.followsSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

/* How the covers look: their size, their shape, and whether read ones are faint. */

@Composable
internal fun CoverSizeSetting(size: LibraryCoverSize, change: (Int) -> Unit) {
    LoopCoverScale(LibraryCoverSize.entries.map { it.label }, size.ordinal, { i ->
        val picked = LibraryCoverSize.entries[i]
        if (picked != size) change(picked.cellSizeDp)
    }, Modifier.testTag(LibraryGridSizeSliderTag).followsSheet())
}

@Composable
internal fun FadeSetting(checked: Boolean, change: (Boolean) -> Unit) {
    Row(
        Modifier.fillMaxWidth().followsSheet().toggleable(checked, role = Role.Switch, onValueChange = change).heightIn(min = 52.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text("Fade read books", Modifier.weight(1f), color = LocalLoopColors.current.onBackground, fontWeight = FontWeight.Bold)
        AppSwitch(checked = checked, onCheckedChange = null)
    }
}

@Composable
internal fun CoverShapeSetting(change: (Boolean) -> Unit) {
    val asPrinted = LocalLibraryCoverAsPrinted.current
    Column(Modifier.followsSheet(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppDivider()
        Text("Cover shape", color = LocalLoopColors.current.muted, style = MaterialTheme.typography.labelLarge)
        AppSegmentedRow(Modifier.fillMaxWidth()) {
            AppSegment(loop = true, selected = !asPrinted, onClick = { change(false) }, label = { Text("All the same") })
            AppSegment(loop = true, selected = asPrinted, onClick = { change(true) }, label = { Text("As printed") })
        }
    }
}
