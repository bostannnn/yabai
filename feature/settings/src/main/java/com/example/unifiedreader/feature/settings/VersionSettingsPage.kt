package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.updates.AppUpdateActions
import com.example.unifiedreader.feature.updates.AppUpdateAutoCheckRow
import com.example.unifiedreader.feature.updates.AppUpdateState
import com.example.unifiedreader.feature.updates.AppUpdateVersionRow
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun VersionSettingsPage(
    versionName: String,
    state: AppUpdateState,
    actions: AppUpdateActions,
    contentTopInset: Dp,
    horizontalPadding: Dp,
) {
    val colors = LocalLoopColors.current
    SettingsPageContainer(contentTopInset = contentTopInset, horizontalPadding = horizontalPadding) {
        Row(
            modifier = Modifier.padding(vertical = AppLayout.headingGap).semantics(mergeDescendants = true) { heading() },
            horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(AppIcons.CollectionsBookmark, null, Modifier.size(LoopSettingsLayout.brandIcon), tint = colors.action)
            Text("Yabai", style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.ExtraBold, color = colors.onBackground)
            Text(versionName, style = MaterialTheme.typography.titleSmall, color = colors.action)
        }
        Column {
            AppUpdateAutoCheckRow(state, actions.onAutoCheckChanged)
            AppDivider(color = colors.hair)
            AppUpdateVersionRow(versionName, state, actions)
            AppDivider(color = colors.hair)
            AppSettingsRow(
                title = "What's new",
                enabled = state.currentRelease != null,
                onClick = actions.onShowWhatsNew,
            )
        }
    }
}
