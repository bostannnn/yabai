package com.example.unifiedreader.ui.components

class AppPlaceTab(
    label: String,
    val selected: Boolean,
    count: Int? = null,
    val onClick: () -> Unit,
) {
    val text = if (count == null) label else "$label $count"
}
