package com.example.unifiedreader

/**
 * The remote sources' preferred server addresses. A failover keeps using the address it settled on
 * (`activeBaseUrl`), so after a fallback to the backup address the app never went back to the primary,
 * such as the LAN address once home again.
 */
interface RemoteServerAddressPreference {
    /** Has each source try its primary address first again on its next request. */
    suspend fun preferPrimaryAddresses()
}

/** Clears only the active address; the source supplies its session copy operation. */
class SourceSessionServerAddressPreference<Session : StoredSourceSession>(
    private val store: SourceSessionStore<Session>,
    private val clear: (Session) -> Session,
) : RemoteServerAddressPreference {
    override suspend fun preferPrimaryAddresses() {
        val session = store.sessionFlow.value ?: return
        if (session.activeBaseUrl != null) store.save(clear(session))
    }
}
