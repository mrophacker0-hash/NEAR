package com.near.assistant

import android.app.Application
import com.google.firebase.Firebase
import com.google.firebase.appcheck.appCheck
import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory
import com.google.firebase.initialize

/**
 * Application entry point. Milestone 2 adds Firebase initialization and
 * App Check: debug builds use the debug provider (requires registering a
 * debug token in the Firebase console once — see the About screen in
 * debug builds for how to retrieve it), release builds use Play
 * Integrity, which requires the app to be signed and distributed through
 * a channel Play Integrity recognizes before it will pass.
 */
class NearApplication : Application() {

    override fun onCreate() {
        super.onCreate()
        Firebase.initialize(context = this)
        Firebase.appCheck.installAppCheckProviderFactory(
            if (BuildConfig.DEBUG) {
                DebugAppCheckProviderFactory.getInstance()
            } else {
                PlayIntegrityAppCheckProviderFactory.getInstance()
            }
        )
    }
}
