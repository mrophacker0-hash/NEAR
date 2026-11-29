package com.near.assistant

import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Requires a connected device or emulator. Not run by Milestone 1's CI job
 * (see the architecture doc's Dependency Plan: instrumented tests need an
 * AVD or physical device, wired into CI in a later milestone). Run this
 * manually on the Vivo Y19s Pro via `gradle connectedDebugAndroidTest` if
 * you set up local instrumentation testing.
 */
@RunWith(AndroidJUnit4::class)
class MainActivityInstrumentedTest {

    @get:Rule
    val composeTestRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun appLaunchesAndShowsChatScreen() {
        composeTestRule.onNodeWithText("Chat").assertExists()
    }
}
