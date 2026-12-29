package com.example.unifiedreader

interface VersionedSourceSession : StoredSourceSession {
    val newerThanTested: Boolean
    val uploadWarning: String? get() = null
    val downloadWarning: String? get() = null
}
