package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.grimmory.GrimmoryRemoteJournalPusher
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.journal.JournalRepository
import javax.inject.Inject

class GrimmorySourceJournalPusher @Inject constructor(
    sessionClient: GrimmoryJournalSessionClientAdapter,
    journalRepository: JournalRepository,
) : SourceRemoteJournalPusher {
    private val pusher = GrimmoryRemoteJournalPusher(sessionClient, journalRepository)
    override val sourceType = SourceType.GRIMMORY
    override val supportedArtifacts = setOf(
        RemoteSyncArtifact.JOURNAL_ENTRY,
        RemoteSyncArtifact.READING_SESSION,
    )

    override suspend fun pushPendingJournalEntries(
        items: List<ReadableItem>,
        artifacts: Set<RemoteSyncArtifact>,
    ): List<Throwable> = pusher.pushPendingJournalEntries(
        items = items,
        pushJournalEntries = RemoteSyncArtifact.JOURNAL_ENTRY in artifacts,
        pushReadingSessions = RemoteSyncArtifact.READING_SESSION in artifacts,
    )
}
