package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.AnnotationEntity

private val palette = linkedMapOf("yellow" to "#FACC15", "green" to "#4ADE80", "blue" to "#38BDF8", "pink" to "#F472B6")
private val fallback = mapOf(
    "#FB923C" to "yellow", "#9CA3AF" to "yellow", "#84CC16" to "green",
    "#22D3EE" to "blue", "#F87171" to "pink", "#C084FC" to "pink",
)
private val hexColor = Regex("[0-9a-fA-F]{6}")
private val channels = listOf(1, 3, 5)
private const val HEX = 16

internal fun highlightHex(name: String) = palette.getValue(name)

internal fun String.normalizedColor(): String {
    val digits = trim().removePrefix("#")
    return if (hexColor.matches(digits)) "#" + digits.uppercase() else this
}

internal fun highlightColor(value: String): String {
    val hex = value.normalizedColor()
    if (!hex.startsWith('#') || !hexColor.matches(hex.drop(1))) return "yellow"
    return fallback[hex] ?: palette.minBy { (_, color) ->
        channels.sumOf { start ->
            val delta = hex.substring(start, start + 2).toInt(HEX) - color.substring(start, start + 2).toInt(HEX)
            delta * delta
        }
    }.key
}

internal val AnnotationEntity.uploadColor get() = remoteColor ?: highlightHex(color)
