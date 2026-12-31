package com.example.unifiedreader.feature.lists

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.ui.components.AppDialogCard
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.appTextButtonOnEdge

internal class ListDeletePrompt(name: String, noun: String, val subtitle: String) {
    val label = "Delete $noun"
    val title = "Delete “$name”?"
}

/** Remember above the compact/expanded layout so moving the trigger doesn't close the dialog. */
internal class ListDeleteConfirmation {
    var isOpen by mutableStateOf(false)
        private set

    fun request() {
        isOpen = true
    }

    fun dismiss() {
        isOpen = false
    }

    fun confirm(onDelete: () -> Unit) {
        if (isOpen) {
            dismiss()
            onDelete()
        }
    }

    @Composable
    fun Trigger(prompt: ListDeletePrompt?, modifier: Modifier = Modifier) {
        if (prompt == null) return
        AppTextButton(onClick = ::request, modifier = modifier.appTextButtonOnEdge()) {
            Text(text = prompt.label, color = MaterialTheme.colorScheme.error, fontWeight = FontWeight.SemiBold)
        }
    }

    @Composable
    fun Dialog(prompt: ListDeletePrompt?, onDelete: () -> Unit, modifier: Modifier = Modifier) {
        if (prompt == null || !isOpen) return
        AppDialogCard(
            onDismissRequest = ::dismiss,
            title = prompt.title,
            subtitle = prompt.subtitle,
            modifier = modifier,
            actions = {
                ListDeleteActions(onDismiss = ::dismiss, onDelete = { confirm(onDelete) })
            },
        )
    }
}
