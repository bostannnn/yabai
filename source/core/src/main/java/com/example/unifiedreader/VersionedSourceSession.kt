package com.example.unifiedreader

interface VersionedSourceSession : StoredSourceSession {
    val newerThanTested: Boolean
    val downloadWarning: String? get() = null
}
