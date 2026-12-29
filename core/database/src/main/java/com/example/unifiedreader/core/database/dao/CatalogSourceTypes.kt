package com.example.unifiedreader.core.database.dao

/**
 * Compile-time SQL allowlist shared by Room's checked queries and the filtered paging query.
 * Includes LOCAL to preserve every currently known value. RemoteCatalogSourceGuardTest pins this
 * list to SourceType.entries: adding a source must update it before the tests can pass.
 */
internal const val KNOWN_CATALOG_SOURCE_TYPES_SQL = "('KAVITA', 'GRIMMORY', 'BOOKORBIT', 'LOCAL')"
