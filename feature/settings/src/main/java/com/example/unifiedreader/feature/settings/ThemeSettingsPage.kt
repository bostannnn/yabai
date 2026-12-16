package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.ui.components.LoopLayout
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.layout.heightIn
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors
import com.example.unifiedreader.ui.theme.loopColors
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppSwitch
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout

@Composable
internal fun ThemeSettingsPage(
    themeMode: ThemeMode,
    onThemeModeSelected: (ThemeMode) -> Unit,
    contentTopInset: Dp,
    horizontalPadding: Dp,
    modifier: Modifier = Modifier,
) {
    val options = if (themeMode.isAvailableInSettings) ThemeMode.settingsEntries else ThemeMode.settingsEntries + themeMode
    SettingsPageContainer(
        contentTopInset = contentTopInset,
        modifier = modifier,
        horizontalPadding = horizontalPadding,
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(
                "Follow device appearance", Modifier.weight(1f), style = MaterialTheme.typography.titleMedium,
                color = LocalLoopColors.current.onBackground,
            )
            val dark = isSystemInDarkTheme()
            AppSwitch(
                checked = themeMode.followsDevice,
                onCheckedChange = { follow ->
                    onThemeModeSelected(if (follow) ThemeMode.SystemDynamic else if (dark) ThemeMode.Graphite else ThemeMode.Paper)
                },
                modifier = Modifier.semantics { contentDescription = "Follow device appearance" },
            )
        }
        AppDivider()
        themeTileGroups(options).asReversed().filterNot { it.second.first().followsDevice }.forEach { (label, groupOptions) ->
            ThemeTileGroup(
                label = label,
                options = groupOptions,
                selected = themeMode,
                onSelected = onThemeModeSelected,
            )
        }
    }
}

/**
 * The theme page's groups, each with its heading: the theme that follows the device first (it is
 * dark on a device in dark mode, so it can't sit under Light), then Light and Dark.
 */
internal fun themeTileGroups(options: List<ThemeMode>): List<Pair<String, List<ThemeMode>>> = listOf(
    "Device" to options.filter(ThemeMode::followsDevice),
    "Light" to options.filterNot { option -> option.isDark || option.followsDevice },
    "Dark" to options.filter(ThemeMode::isDark),
).filter { (_, groupOptions) -> groupOptions.isNotEmpty() }

@Composable
private fun ThemeTileGroup(
    label: String,
    options: List<ThemeMode>,
    selected: ThemeMode,
    onSelected: (ThemeMode) -> Unit,
) {
    if (options.isEmpty()) return
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(label, color = LocalLoopColors.current.onBackground, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
        BoxWithConstraints {
            val columns = (maxWidth / ThemeTileMinWidth).toInt().coerceIn(2, 4)
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                options.chunked(columns).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        row.forEach { option ->
                            ThemeTile(
                                option = option,
                                selected = option == selected,
                                onClick = { onSelected(option) },
                                modifier = Modifier.weight(1f),
                            )
                        }
                        repeat(columns - row.size) {
                            Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ThemeTile(
    option: ThemeMode,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    val preview = loopColors(option.storageValue, MaterialTheme.colorScheme)
    val shape = RoundedCornerShape(LoopLayout.controlRadius)
    Column(
        modifier.selectable(selected, role = Role.RadioButton, onClick = onClick),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 72.dp)
                .background(preview.background, shape)
                .border(if (selected) 2.dp else 1.dp, if (selected) colors.primary else colors.hair, shape)
                .padding(horizontal = AppLayout.inset),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                "Aa", Modifier.weight(1f).clearAndSetSemantics {}, color = preview.primary,
                fontFamily = FontFamily.Serif, fontWeight = FontWeight.Bold, fontSize = 32.sp,
            )
            ThemeDot(preview)
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(option.label, color = colors.onBackground, style = MaterialTheme.typography.labelLarge)
            if (selected) Icon(AppIcons.Check, null, tint = colors.primary, modifier = Modifier.size(18.dp))
        }
    }
}

@Composable
internal fun ThemeDot(colors: LoopColors = LocalLoopColors.current) {
    Box(Modifier.size(32.dp).border(1.dp, colors.hair, CircleShape), contentAlignment = Alignment.Center) {
        Box(Modifier.size(13.dp).background(colors.primary, CircleShape))
    }
}

private val ThemeTileMinWidth: Dp = 200.dp
