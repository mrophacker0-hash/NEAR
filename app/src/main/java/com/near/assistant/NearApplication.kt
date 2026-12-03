package com.near.assistant

import android.app.Application
import com.google.firebase.Firebase
import com.google.firebase.appcheck.appCheck
import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory
import com.google.firebase.initialize
import com.near.assistant.voice.SpeechOutputManager

/**
 * Application entry point. Owns the single shared SpeechOutputManager
 * (TextToSpeech is expensive to initialize, so it's created once here
 * rather than per-screen) alongside Firebase initialization.
 */
class NearApplication : Application() {

    lateinit var speechOutputManager: SpeechOutputManager
        private set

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
        speechOutputManager = SpeechOutputManager(this)
    }
}
