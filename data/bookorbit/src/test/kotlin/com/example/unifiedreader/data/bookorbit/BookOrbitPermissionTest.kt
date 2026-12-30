package com.example.unifiedreader.data.bookorbit

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitPermissionTest {
    @Test
    fun superuserCanDownloadWithEmptyMissingOrNullPermissions() = withApi(
        Exchange("GET auth/me", fixture("auth-me-superuser")),
        Exchange("GET auth/me", """{"isSuperuser":true,"permissions":["*"]}"""),
        Exchange("GET auth/me", """{"isSuperuser":true}"""),
        Exchange("GET auth/me", """{"isSuperuser":true,"permissions":null}"""),
    ) {
        assertTrue(catalog.getMe().canDownload)
        assertTrue(catalog.getMe().canDownload)
        assertTrue(catalog.getMe().canDownload)
        assertTrue(catalog.getMe().canDownload)
    }

    @Test
    fun ordinaryMissingAndNullRolesNeedExplicitDownloadPermission() = withApi(
        Exchange("GET auth/me", fixture("auth-me")),
        Exchange("GET auth/me", """{"isSuperuser":false,"permissions":[]}"""),
        Exchange("GET auth/me", """{"permissions":["library_download"]}"""),
        Exchange("GET auth/me", """{"permissions":["other"]}"""),
        Exchange("GET auth/me", """{"isSuperuser":false,"permissions":["*"]}"""),
        Exchange("GET auth/me", """{"isSuperuser":null,"permissions":null}"""),
    ) {
        assertTrue(catalog.getMe().canDownload)
        assertFalse(catalog.getMe().canDownload)
        assertTrue(catalog.getMe().canDownload)
        assertFalse(catalog.getMe().canDownload)
        assertFalse(catalog.getMe().canDownload)
        assertFalse(catalog.getMe().canDownload)
    }
}
