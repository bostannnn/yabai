package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.statusFor
import com.example.unifiedreader.core.database.dao.ReadingStatusDao
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.data.grimmory.grimmorySetAside
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject

class GrimmoryProgressSyncService @Inject constructor(
    private val grimmoryApiFactory: GrimmoryApiFactory,
    private val grimmoryCredentialStore: GrimmoryCredentialStore,
    private val readerSessionStore: ReaderSessionStore,
    private val nowEpochMillis: () -> Long = System::currentTimeMillis,
    private val statuses: ReadingStatusDao? = null,
) : SourceProgressSync {
    override val sourceType: SourceType = SourceType.GRIMMORY

    private val sessionRequestRunner = GrimmoryStoredSessionRequestRunner(grimmoryCredentialStore)

    override suspend fun syncItem(
        item: ReadableItem,
    ) {
        if (!supports(item)) return
        readerSessionStore.progressStoreForPull().use { store -> pullItem(item, store) }
    }

    private suspend fun pullItem(item: ReadableItem, progressSyncStore: ProgressSyncStore) {
        val session = grimmoryCredentialStore.activeSessionFor(item) ?: return
        val remoteItemId = item.remoteId ?: return
        val before = statuses?.statusFor(item.id)
        val entry = runWithStoredSessionAddressFailover(
            sessionStore = grimmoryCredentialStore,
            session = session,
            createApi = grimmoryApiFactory::create,
        ) { api, activeSession ->
            sessionRequestRunner.run(
                api = api,
                session = activeSession,
            ) { accessToken ->
                api.getBookEntry(
                    accessToken = accessToken,
                    bookId = remoteItemId,
                )
            }
        }
        if (entry != null) {
            val observed = entry.readStatus.grimmorySetAside()
            if (observed != before) statuses?.setAside(listOf(item.id), observed)
            applyRemoteProgressSyncDecision(
                store = progressSyncStore,
                item = entry.item,
                pageCount = entry.item.pageCount,
                decision = decideRemoteProgressSync(
                    local = progressSyncStore.getProgress(entry.item),
                    remote = entry.progress,
                    nowEpochMillis = nowEpochMillis(),
                    missingRemoteClearsLocal = entry.isExplicitUnreadReset,
                    remoteClearOverridesLocal = false,
                ),
            )
        }
    }

    override suspend fun pushPendingProgress(
        items: List<ReadableItem>,
    ): List<SourceProgressSyncFailure> {
        val session = grimmoryCredentialStore.sessionFlow.value ?: return emptyList()
        val grimmoryItems = items.forActiveGrimmoryServer(session)
        if (grimmoryItems.isEmpty()) return emptyList()
        return runWithStoredSessionAddressFailover(
            sessionStore = grimmoryCredentialStore,
            session = session,
            createApi = grimmoryApiFactory::create,
        ) { api, activeSession ->
            val result = pushDirtyGrimmoryProgress(
                api = api,
                initial = GrimmorySyncTokens(activeSession.accessToken, activeSession.refreshToken, null),
                items = grimmoryItems,
                readerSessionStore = readerSessionStore,
                statuses = statuses,
            )
            result.refreshedSession?.let { refreshedSession ->
                grimmoryCredentialStore.save(
                    activeSession.copy(
                        accessToken = refreshedSession.accessToken,
                        refreshToken = refreshedSession.refreshToken,
                    ),
                )
            }
            result.value.map { throwable ->
                SourceProgressSyncFailure(
                    sourceType = sourceType,
                    throwable = throwable,
                    blocksDependentArtifacts = throwable.blocksDependentRemoteArtifacts(),
                )
            }
        }
    }
}

private fun Throwable.blocksDependentRemoteArtifacts(): Boolean =
    isRemoteServerAddressRetryableFailure() || this is com.example.unifiedreader.data.grimmory.GrimmoryUnauthorizedException
