package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.SourceStartMode

internal fun restoreSourceStartRequest(saved: String): SourceStartRequest? =
    saved.takeIf(String::isNotEmpty)?.let {
        val (mode, server) = it.split(':', limit = 2)
        val source = if (server.isEmpty()) null else {
            SourceType.entries.firstOrNull { candidate -> candidate.name == server } ?: return@let null
        }
        SourceStartRequest(mode = SourceStartMode.valueOf(mode), server = source)
    }
