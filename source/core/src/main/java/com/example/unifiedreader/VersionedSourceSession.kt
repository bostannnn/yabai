package com.example.unifiedreader

interface VersionedSourceSession : StoredSourceSession {
    val newerThanTested: Boolean
}
