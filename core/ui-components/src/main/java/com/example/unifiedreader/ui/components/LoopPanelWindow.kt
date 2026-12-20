package com.example.unifiedreader.ui.components

import android.os.Build
import android.view.WindowManager
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogWindowProvider

/** The window manager may disable blur on low-power devices. The scrim stays in place. */
@Composable
internal fun LoopPanelWindow() {
    val window = (LocalView.current.parent as? DialogWindowProvider)?.window ?: return
    val blur = with(LocalDensity.current) { 7.dp.roundToPx() }
    DisposableEffect(window, blur) {
        val previous = WindowManager.LayoutParams().apply { copyFrom(window.attributes) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            window.attributes = window.attributes.apply {
                flags = flags or WindowManager.LayoutParams.FLAG_BLUR_BEHIND
                blurBehindRadius = blur
            }
        }
        onDispose { window.attributes = previous }
    }
}
