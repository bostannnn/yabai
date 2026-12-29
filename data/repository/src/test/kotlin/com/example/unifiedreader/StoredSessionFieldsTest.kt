package com.example.unifiedreader

import java.util.UUID
import org.junit.Assert.assertFalse
import org.junit.Test

class StoredSessionFieldsTest {
    @Test
    fun decryptedTokensStayOutOfDiagnostics() {
        val fields = StoredSessionFields(
            "", "", null, null, "", UUID.randomUUID().toString(), UUID.randomUUID().toString(),
        )
        assertFalse(fields.accessToken in fields.toString())
        assertFalse(checkNotNull(fields.refreshToken) in fields.toString())
    }
}
