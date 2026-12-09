package com.near.assistant.security

import android.os.Build
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity

/**
 * Wraps Android's own BiometricPrompt — real fingerprint/face/PIN
 * authentication via the OS, never a bypass of the lock screen. Falls
 * back to PIN/pattern/password if no biometric is enrolled (combining
 * BIOMETRIC_WEAK with DEVICE_CREDENTIAL is only reliable from API 30 per
 * Android's own compatibility notes, so older OS versions fall back to
 * BIOMETRIC_WEAK alone). If the device has no secure lock screen set up
 * at all, authentication is skipped rather than permanently blocking the
 * user out of a feature they have no way to unlock.
 */
object BiometricAuthManager {

    private fun allowedAuthenticators(): Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
    } else {
        BiometricManager.Authenticators.BIOMETRIC_WEAK
    }

    fun isAvailable(activity: FragmentActivity): Boolean {
        val manager = BiometricManager.from(activity)
        return manager.canAuthenticate(allowedAuthenticators()) == BiometricManager.BIOMETRIC_SUCCESS
    }

    fun authenticate(
        activity: FragmentActivity,
        title: String,
        subtitle: String,
        onSuccess: () -> Unit,
        onFailure: (String) -> Unit
    ) {
        if (!isAvailable(activity)) {
            // No usable biometric or device credential enrolled — proceed
            // without blocking the user, rather than locking them out of
            // a feature because they haven't set up a screen lock.
            onSuccess()
            return
        }

        val executor = ContextCompat.getMainExecutor(activity)
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                onSuccess()
            }

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                onFailure(errString.toString())
            }

            override fun onAuthenticationFailed() {
                // A single failed attempt (e.g. wrong fingerprint read) —
                // the prompt stays open for another try, not final.
            }
        }

        val prompt = BiometricPrompt(activity, executor, callback)
        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setAllowedAuthenticators(allowedAuthenticators())
            .build()

        prompt.authenticate(promptInfo)
    }
}
