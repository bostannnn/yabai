package com.example.unifiedreader.feature.library

import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEvent
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.changedToDown
import androidx.compose.ui.node.ModifierNodeElement
import androidx.compose.ui.node.PointerInputModifierNode
import androidx.compose.ui.platform.InspectorInfo
import androidx.compose.ui.unit.IntSize

/**
 * A cover takes a tap, a long press and its menu only once it shows: until its [alpha] is half way, a finger on it does
 * nothing but scroll the list, which looks for a drag whether or not the press was taken.
 */
internal fun Modifier.touchedOnceShown(alpha: () -> Float): Modifier = this then ShownTouchElement(alpha)

private data class ShownTouchElement(private val alpha: () -> Float) : ModifierNodeElement<ShownTouchNode>() {
    override fun create() = ShownTouchNode(alpha)

    override fun update(node: ShownTouchNode) {
        node.alpha = alpha
    }

    override fun InspectorInfo.inspectableProperties() {
        name = "touchedOnceShown"
    }
}

private class ShownTouchNode(var alpha: () -> Float) : Modifier.Node(), PointerInputModifierNode {
    override fun onPointerEvent(pointerEvent: PointerEvent, pass: PointerEventPass, bounds: IntSize) {
        if (pass != PointerEventPass.Initial || alpha() >= Shown) return
        pointerEvent.changes.forEach { if (it.changedToDown()) it.consume() }
    }

    override fun onCancelPointerInput() = Unit
}

private const val Shown = 0.5f
