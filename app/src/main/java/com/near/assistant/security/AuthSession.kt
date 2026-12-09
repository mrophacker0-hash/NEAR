package com.near.assistant.security

/**
 * A lightweight, in-memory "session": once the user authenticates for
 * one sensitive action, further sensitive actions within the window
 * don't re-prompt. Resets naturally on process death — nothing here is
 * persisted, by design, since a session shouldn't outlive the app
 * process.
 */
object AuthSession {
    private const val SESSION_WINDOW_MS = 5 * 60 * 1000L
    private var lastAuthenticatedAt: Long = 0L

    fun markAuthenticated() {
        lastAuthenticatedAt = System.currentTimeMillis()
    }

    fun isRecentlyAuthenticated(): Boolean =
        System.currentTimeMillis() - lastAuthenticatedAt < SESSION_WINDOW_MS
}
