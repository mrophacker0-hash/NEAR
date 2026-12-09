package com.near.assistant.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import androidx.fragment.app.FragmentActivity
import com.near.assistant.security.BiometricAuthManager

/**
 * Returns a function that triggers Android's BiometricPrompt, anchored
 * to whatever Activity currently hosts this Composable. Used by every
 * screen that gates a sensitive action behind authentication, so the
 * BiometricPrompt setup isn't duplicated per screen.
 */
@Composable
fun rememberBiometricAuthLauncher(): (
    title: String,
    subtitle: String,
    onSuccess: () -> Unit,
    onFailure: (String) -> Unit
) -> Unit {
    val context = LocalContext.current
    return { title, subtitle, onSuccess, onFailure ->
        val activity = context as? FragmentActivity
        if (activity == null) {
            onFailure("Biometric prompt isn't available here.")
        } else {
            BiometricAuthManager.authenticate(activity, title, subtitle, onSuccess, onFailure)
        }
    }
}
