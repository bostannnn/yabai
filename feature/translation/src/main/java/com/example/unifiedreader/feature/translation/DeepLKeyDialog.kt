package com.example.unifiedreader.feature.translation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSheetLayout
import com.example.unifiedreader.ui.components.AppDialogDismissButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType
import kotlinx.coroutines.launch

/**
 * Adding or changing your DeepL key. Check and save asks DeepL first: a refused key says so
 * under the field and nothing is saved. With a key saved already, Remove key is offered too.
 */
@Composable
fun DeepLKeyDialog(
    account: DeepLAccount,
    hasKey: Boolean,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
) {
    DeepLKeyEntry(hasKey, account::saveKey, account::removeKey, onDismissRequest, modifier)
}

@Composable
fun DeepLKeyEntry(
    hasKey: Boolean,
    onSave: suspend (String) -> DeepLFailure?,
    onRemove: () -> Unit,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var key by remember { mutableStateOf("") }
    var checking by remember { mutableStateOf(false) }
    var problem by remember { mutableStateOf<DeepLFailure?>(null) }
    val scope = rememberCoroutineScope()
    val save = {
        if (key.isNotBlank() && !checking) {
            checking = true
            problem = null
            scope.launch {
                val failure = onSave(key)
                checking = false
                if (failure == null) onDismissRequest() else problem = failure
            }
        }
    }
    AppSheetLayout(
        onDismissRequest = onDismissRequest,
        dismissEnabled = !checking,
        skipPartiallyExpanded = true,
        containerColor = LocalLoopColors.current.background,
    ) { hide ->
        AppPanelHeader("DeepL key", onClose = if (checking) null else hide)
        Column(
            modifier = modifier.fillMaxWidth().weight(1f, fill = false)
                .verticalScroll(rememberScrollState()).padding(horizontal = AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            Text("Enter your DeepL API key to check it before saving.", style = LoopType.synopsis)
            DeepLKeyField(
                key = key,
                onKeyChange = { value ->
                    key = value
                    problem = null
                },
                problem = problem,
                enabled = !checking,
                onDone = { save() },
            )
            Text(
                TranslationCopy.DeepLPrivacy,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            if (hasKey) {
                AppTextButton(onClick = { onRemove(); onDismissRequest() }, enabled = !checking) {
                    Text(TranslationCopy.RemoveKey)
                }
            }
        }
        Column(
            modifier = Modifier.fillMaxWidth().imePadding().padding(AppLayout.inset),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            DeepLKeyActions(checking, key.isNotBlank(), save, hide)
        }
    }
}

@Composable
private fun DeepLKeyActions(checking: Boolean, canSave: Boolean, onSave: () -> Unit, onCancel: () -> Unit) {
    if (checking) {
        AppButtonSpinner()
    } else {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            LoopPrimaryAction(TranslationCopy.CheckAndSave, AppIcons.ArrowForward, onClick = onSave, enabled = canSave)
            AppDialogDismissButton(TranslationCopy.Cancel, onClick = onCancel)
        }
    }
}

/** The key, with where to find it underneath, or why DeepL refused it. */
@Composable
private fun DeepLKeyField(
    key: String,
    onKeyChange: (String) -> Unit,
    problem: DeepLFailure?,
    enabled: Boolean,
    onDone: () -> Unit,
) {
    AppTextField(
        value = key,
        onValueChange = onKeyChange,
        label = { Text(TranslationCopy.ApiKey) },
        singleLine = true,
        visualTransformation = PasswordVisualTransformation(),
        isError = problem != null,
        enabled = enabled,
        supportingText = {
            Text(
                problem?.let(TranslationCopy::keyProblem) ?: TranslationCopy.DeepLKeyWhere,
                modifier = Modifier.semantics { if (problem != null) liveRegion = LiveRegionMode.Polite },
            )
        },
        keyboardOptions = KeyboardOptions(
            keyboardType = KeyboardType.Password,
            imeAction = ImeAction.Done,
            autoCorrectEnabled = false,
        ),
        keyboardActions = KeyboardActions(onDone = { onDone() }),
        modifier = Modifier.fillMaxWidth(),
    )
}
