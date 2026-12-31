package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight

/**
 * Done below a sheet's scrolling content. Pass null for [fontWeight] to inherit [AppButton]'s
 * label weight, as in List order. Tag sorting and What Lists shows use bold.
 */
@Composable
fun AppSheetDoneButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    fontWeight: FontWeight? = FontWeight.Bold,
) {
    AppButton(
        onClick = onClick,
        modifier = modifier.fillMaxWidth().padding(AppLayout.inset),
        enabled = enabled,
    ) {
        Text("Done", fontWeight = fontWeight)
        Icon(AppIcons.Check, contentDescription = null, modifier = Modifier.padding(start = AppLayout.headingGap))
    }
}
