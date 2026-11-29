package com.near.assistant

import com.near.assistant.ui.navigation.NearDestination
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class NearDestinationTest {

    @Test
    fun everyDestinationHasAUniqueNonBlankRoute() {
        val routes = NearDestination.entries.map { it.route }
        assertEquals(routes.size, routes.toSet().size)
        assertTrue(routes.all { it.isNotBlank() })
    }

    @Test
    fun chatIsTheStartDestination() {
        assertEquals("chat", NearDestination.Chat.route)
    }
}
