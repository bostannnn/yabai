package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SheetState
import androidx.compose.material3.SheetValue
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.collapse
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.expand
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.ui.components.R
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import kotlinx.coroutines.launch

/**
 * The app's modal bottom sheet: 34 dp top corners and the kit's own drag handle, on [containerColor] (the
 * theme's base surface when unspecified, or a cover's first tint). With [skipPartiallyExpanded] a tall sheet
 * opens all the way instead of stopping halfway. The content gets a `hide` that slides the sheet away before
 * dismissing it: a button that closes the sheet calls it instead of removing the sheet, so it leaves the way
 * it came. [AppSideSheet] opens as one on Compact windows.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AppSheetLayout(
    onDismissRequest: () -> Unit,
    skipPartiallyExpanded: Boolean = false,
    containerColor: Color = Color.Unspecified,
    dismissEnabled: Boolean = true,
    content: @Composable ColumnScope.(hide: () -> Unit) -> Unit,
) {
    val semanticColors = UnifiedReaderThemeTokens.colors
    val canDismiss = rememberUpdatedState(dismissEnabled)
    val sheetState = rememberModalBottomSheetState(
        skipPartiallyExpanded = skipPartiallyExpanded,
        confirmValueChange = { target -> target != SheetValue.Hidden || canDismiss.value },
    )
    val scope = rememberCoroutineScope()
    val sheetShape = RoundedCornerShape(
        topStart = AppSheetDefaults.cornerRadius,
        topEnd = AppSheetDefaults.cornerRadius,
    )
    val hide: () -> Unit = {
        scope.launch {
            sheetState.hide()
            if (!sheetState.isVisible) onDismissRequest()
        }
    }

    val zoom = LocalSheetZoom.current.takeIf { LocalLoopDetail.current }
    ModalBottomSheet(
        modifier = zoom?.motion(sheetState) ?: Modifier,
        onDismissRequest = { if (canDismiss.value) onDismissRequest() },
        sheetState = sheetState,
        containerColor = containerColor.takeOrElse { semanticColors.surfaceBase },
        shape = sheetShape,
        scrimColor = Color(0x66080713),
        dragHandle = null,
        contentWindowInsets = { WindowInsets(0, 0, 0, 0) },
    ) {
        LoopPanelWindow()
        // The sheet is its own window, so toasts raised from it show inside it.
        Box(zoom?.body ?: Modifier) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .sheetInsets(zoom != null),
            ) {
                AppSheetHandle(sheetState, dismissEnabled, hide)
                content(hide)
            }
            AppToastHost(modifier = Modifier.matchParentSize())
        }
    }
}

// Material consumes the status inset as the sheet slides down. The zoom
// cancels that slide, so its header needs the expanded top inset throughout.
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Modifier.sheetInsets(zoom: Boolean): Modifier {
    val insets = BottomSheetDefaults.windowInsets
    if (!zoom) return windowInsetsPadding(insets)
    val top = insets.only(WindowInsetsSides.Top)
    return padding(top.asPaddingValues()).consumeWindowInsets(top).windowInsetsPadding(insets)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ColumnScope.AppSheetHandle(sheetState: SheetState, dismissEnabled: Boolean, hide: () -> Unit) {
    val scope = rememberCoroutineScope()
    val dismissLabel = stringResource(R.string.app_sheet_dismiss)
    val expandLabel = stringResource(R.string.app_sheet_expand)
    val collapseLabel = stringResource(R.string.app_sheet_collapse)
    Box(
        modifier = Modifier
            .align(Alignment.CenterHorizontally)
            .semantics(mergeDescendants = true) {
                if (dismissEnabled) dismiss(dismissLabel) {
                    hide()
                    true
                }
                when (sheetState.currentValue) {
                    SheetValue.PartiallyExpanded -> expand(expandLabel) {
                        scope.launch { sheetState.expand() }
                        true
                    }
                    SheetValue.Expanded -> {
                        if (sheetState.hasPartiallyExpandedState) {
                            collapse(collapseLabel) {
                                scope.launch { sheetState.partialExpand() }
                                true
                            }
                        }
                    }
                    SheetValue.Hidden -> Unit
                }
            },
    ) {
        Box(
            modifier = Modifier
                .padding(vertical = if (LocalLoopDetail.current) 6.dp else AppSheetDefaults.handleVerticalPadding)
                .size(width = AppSheetDefaults.handleWidth, height = AppSheetDefaults.handleHeight)
                .background(
                    MaterialTheme.colorScheme.onSurface.copy(alpha = 0.22f),
                    RoundedCornerShape(AppSheetDefaults.handleCornerRadius),
                ),
        )
    }
}

object AppSheetDefaults {
    val cornerRadius: Dp = 34.dp
    val handleWidth: Dp = 38.dp
    val handleHeight: Dp = 4.dp
    val handleCornerRadius: Dp = 2.dp

    /** Space above and below the handle (Material's is 22 dp, which left a tall empty band). */
    val handleVerticalPadding: Dp = 5.dp
}
