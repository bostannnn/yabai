package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopMembershipRow
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.LoopNameField

/**
 * A name for a new list, then where to keep it: on this device in your order, or on one of
 * [servers] (each connected and, from Add to list, holding every book going in) as a Kavita
 * reading list or a Grimmory shelf. Each place is a row with its line always shown, so the
 * choice reads before it is made. [subtitle] says what goes into it ("Harbor Lights #7 goes
 * into it") when it was opened from Add to list.
 */
@Composable
fun NewListDialog(
    onCreate: (name: String, server: NewListServer?) -> Unit,
    onDismiss: () -> Unit,
    subtitle: String? = null,
    servers: List<NewListServer> = emptyList(),
    title: String = "New list",
    creating: Boolean = false,
    // What keeping it on this device means; a smart list's says something else than "in your order".
    onDeviceLine: String = OnThisDeviceLine,
) {
    var name by rememberSaveable { mutableStateOf("") }
    var chosen by rememberSaveable { mutableStateOf<String?>(null) }
    val server = servers.firstOrNull { it.name == chosen }
    val focus = remember { FocusRequester() }
    LoopDetailSheet(onDismissRequest = onDismiss) {
        AppPanelHeader(
            title = title, subtitle = subtitle, onClose = { dismiss() }, prominent = true,
        )
        Column(
            modifier = Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            if (creating) {
                Text(name, Modifier.padding(AppLayout.inset))
                return@Column
            }
            LaunchedEffect(Unit) { focus.requestFocus() }
            LoopNameField(
                label = "Name",
                value = name,
                onValueChange = { name = it },
                modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset).focusRequester(focus),
            )
            Column(verticalArrangement = Arrangement.spacedBy(KeepItTileGap)) {
                AppSheetLabel(text = "Save to")
                if (chosen != null && server == null) Text("$chosen is unavailable. Choose another location.")
                ListDestinationRow("On this device", onDeviceLine, chosen == null, local = true) { chosen = null }
                servers.forEach { option ->
                    ListDestinationRow(
                        title = "On ${option.name}",
                        line = option.description,
                        selected = server == option,
                        onClick = { chosen = option.name },
                    )
                }
            }
        }
        Box(Modifier.padding(AppLayout.inset)) {
            LoopPrimaryAction(
                label = if (creating) "Creating…" else "Create list",
                icon = AppIcons.Add,
                enabled = !creating && name.isNotBlank() && (chosen == null || server != null),
                onClick = { onCreate(name.trim(), server) },
            )
        }
    }
}

@Composable
internal fun ListDestinationRow(title: String, line: String, selected: Boolean, local: Boolean = false, onClick: () -> Unit) {
    LoopMembershipRow(
        title, line, selected, onChange = { onClick() },
        leading = { Icon(if (local) AppIcons.Folder else AppIcons.ViewList, null) },
    )
}

private val KeepItTileGap = 4.dp

private const val OnThisDeviceLine = "Books from every source, in your order."

/** A server a new list can be kept on, and what that means: "A Grimmory shelf, also in Grimmory's web app…". */
data class NewListServer(
    val sourceType: SourceType,
    val description: String,
) {
    val name: String get() = sourceType.displayName()

    companion object {
        fun shelf(sourceType: SourceType): NewListServer = sourceType.displayName().let { name ->
            NewListServer(sourceType, sourceType.profile.shelfDescription ?: "A shelf, also in $name's web app. $name books only.")
        }

        fun readingList(sourceType: SourceType): NewListServer = sourceType.displayName().let { name ->
            NewListServer(sourceType, "A reading list, also in $name's web reader. $name issues only.")
        }
    }
}
