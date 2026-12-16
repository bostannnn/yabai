package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton
import com.example.unifiedreader.ui.components.AppLayout

@Composable
fun ListDeleteActions(onDismiss: () -> Unit, onDelete: () -> Unit, modifier: Modifier = Modifier) {
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppDialogDismissButton(text = "Cancel", modifier = Modifier.fillMaxWidth(), onClick = onDismiss)
        AppDialogConfirmButton(
            text = "Delete",
            modifier = Modifier.fillMaxWidth(),
            destructive = true,
            onClick = onDelete,
        )
    }
}
