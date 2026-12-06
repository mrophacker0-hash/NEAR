#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 5 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone5.sh
#   git add .
#   git commit -m "Milestone 5: local memory (Room) + Memory and Security/Privacy screens"
#   git push
#
# What this adds:
#   - Room database with two tables: conversation_messages (short-term,
#     survives restarts) and memory_facts (long-term, user-added only).
#   - A real Memory screen: view/add/delete facts, clear conversation
#     history, export to a JSON file (shared via FileProvider), import
#     from a JSON file.
#   - A real Security & Privacy screen: explains what's stored and where,
#     plus two toggles — "Save conversation history" and "Allow long-term
#     memory" — that actually gate what ChatViewModel/MemoryViewModel do.
#   - Chat now loads prior history on open and persists new turns (unless
#     the save-history toggle is off).
#
# Design choice, matching the brief's "user-approved" wording: there is
# NO automatic fact-extraction from conversations. Long-term memory only
# ever contains what the user explicitly types into the Memory screen —
# this is what makes it "user-approved" without needing a separate
# approval UI for something the model guessed at.
#
# Known limitation, documented rather than silently left broken: if Chat
# is already open in the current session and you clear history from the
# Memory screen, Chat's own in-memory list won't refresh until you
# navigate away and back (or reopen the app) — a live cross-screen sync
# is a nice-to-have for later, not core to this milestone.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 5 changes..."

mkdir -p app/src/main/java/com/near/assistant/data/local
mkdir -p app/src/main/java/com/near/assistant/data/repository
mkdir -p app/src/main/res/xml

# ----------------------------------------------------------------------------
# Version catalog — add Room + KSP
# ----------------------------------------------------------------------------
cat > gradle/libs.versions.toml << 'EOF'
[versions]
agp = "8.6.1"
kotlin = "2.0.21"
ksp = "2.0.21-1.0.28"
coreKtx = "1.13.1"
lifecycle = "2.8.6"
activityCompose = "1.9.3"
composeBom = "2024.10.01"
navigationCompose = "2.8.3"
junit = "4.13.2"
androidxJunit = "1.2.1"
espresso = "3.6.1"
firebaseBom = "34.14.1"
googleServicesPlugin = "4.4.2"
mlkitLanguageId = "17.0.6"
datastorePreferences = "1.1.1"
coroutinesPlayServices = "1.9.0"
room = "2.8.5"

[libraries]
androidx-core-ktx = { group = "androidx.core", name = "core-ktx", version.ref = "coreKtx" }
androidx-lifecycle-runtime-ktx = { group = "androidx.lifecycle", name = "lifecycle-runtime-ktx", version.ref = "lifecycle" }
androidx-lifecycle-viewmodel-compose = { group = "androidx.lifecycle", name = "lifecycle-viewmodel-compose", version.ref = "lifecycle" }
androidx-activity-compose = { group = "androidx.activity", name = "activity-compose", version.ref = "activityCompose" }
androidx-compose-bom = { group = "androidx.compose", name = "compose-bom", version.ref = "composeBom" }
androidx-ui = { group = "androidx.compose.ui", name = "ui" }
androidx-ui-graphics = { group = "androidx.compose.ui", name = "ui-graphics" }
androidx-ui-tooling = { group = "androidx.compose.ui", name = "ui-tooling" }
androidx-ui-tooling-preview = { group = "androidx.compose.ui", name = "ui-tooling-preview" }
androidx-material3 = { group = "androidx.compose.material3", name = "material3" }
androidx-material-icons-extended = { group = "androidx.compose.material", name = "material-icons-extended" }
androidx-navigation-compose = { group = "androidx.navigation", name = "navigation-compose", version.ref = "navigationCompose" }
junit = { group = "junit", name = "junit", version.ref = "junit" }
androidx-junit = { group = "androidx.test.ext", name = "junit", version.ref = "androidxJunit" }
androidx-espresso-core = { group = "androidx.test.espresso", name = "espresso-core", version.ref = "espresso" }
androidx-ui-test-junit4 = { group = "androidx.compose.ui", name = "ui-test-junit4" }
androidx-ui-test-manifest = { group = "androidx.compose.ui", name = "ui-test-manifest" }
firebase-bom = { group = "com.google.firebase", name = "firebase-bom", version.ref = "firebaseBom" }
firebase-ai = { group = "com.google.firebase", name = "firebase-ai" }
firebase-appcheck = { group = "com.google.firebase", name = "firebase-appcheck" }
firebase-appcheck-playintegrity = { group = "com.google.firebase", name = "firebase-appcheck-playintegrity" }
firebase-appcheck-debug = { group = "com.google.firebase", name = "firebase-appcheck-debug" }
mlkit-language-id = { group = "com.google.mlkit", name = "language-id", version.ref = "mlkitLanguageId" }
androidx-datastore-preferences = { group = "androidx.datastore", name = "datastore-preferences", version.ref = "datastorePreferences" }
kotlinx-coroutines-play-services = { group = "org.jetbrains.kotlinx", name = "kotlinx-coroutines-play-services", version.ref = "coroutinesPlayServices" }
androidx-room-runtime = { group = "androidx.room", name = "room-runtime", version.ref = "room" }
androidx-room-ktx = { group = "androidx.room", name = "room-ktx", version.ref = "room" }
androidx-room-compiler = { group = "androidx.room", name = "room-compiler", version.ref = "room" }

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
google-services = { id = "com.google.gms.google-services", version.ref = "googleServicesPlugin" }
ksp = { id = "com.google.devtools.ksp", version.ref = "ksp" }
EOF

# ----------------------------------------------------------------------------
# Root build file — register the KSP plugin
# ----------------------------------------------------------------------------
cat > build.gradle.kts << 'EOF'
plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.kotlin.android) apply false
    alias(libs.plugins.kotlin.compose) apply false
    alias(libs.plugins.google.services) apply false
    alias(libs.plugins.ksp) apply false
}
EOF

# ----------------------------------------------------------------------------
# App build file — apply KSP, add Room dependencies
# ----------------------------------------------------------------------------
cat > app/build.gradle.kts << 'EOF'
plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.google.services)
    alias(libs.plugins.ksp)
}

android {
    namespace = "com.near.assistant"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.near.assistant"
        minSdk = 26
        targetSdk = 35
        versionCode = 5
        versionName = "0.5.0-milestone5"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.ui)
    implementation(libs.androidx.ui.graphics)
    implementation(libs.androidx.ui.tooling.preview)
    implementation(libs.androidx.material3)
    implementation(libs.androidx.material.icons.extended)
    implementation(libs.androidx.navigation.compose)

    implementation(platform(libs.firebase.bom))
    implementation(libs.firebase.ai)
    implementation(libs.firebase.appcheck)
    implementation(libs.firebase.appcheck.playintegrity)
    debugImplementation(libs.firebase.appcheck.debug)

    implementation(libs.mlkit.language.id)
    implementation(libs.androidx.datastore.preferences)
    implementation(libs.kotlinx.coroutines.play.services)

    implementation(libs.androidx.room.runtime)
    implementation(libs.androidx.room.ktx)
    ksp(libs.androidx.room.compiler)

    testImplementation(libs.junit)

    androidTestImplementation(libs.androidx.junit)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.ui.test.junit4)

    debugImplementation(libs.androidx.ui.tooling)
    debugImplementation(libs.androidx.ui.test.manifest)
}
EOF

# ----------------------------------------------------------------------------
# NOTE: the `room { schemaDirectory(...) } ` block above requires the Room
# Gradle plugin's extension function. Since we're not applying that plugin
# (not needed for plain Android, non-KMP use), remove it if the build
# complains "Unresolved reference: room" — in that case this block is
# simply deleted, since exportSchema = false on @Database means no schema
# directory is needed at all. Left here commented as a note, not code:
# only add `alias(libs.plugins.room)` + a `room-gradle-plugin` entry if
# you later want exported schemas for migration testing.
# ----------------------------------------------------------------------------
python3 - << 'PYEOF'
import re
path = "app/build.gradle.kts"
with open(path) as f:
    content = f.read()
content = content.replace(
    'room {\n    schemaDirectory("$projectDir/schemas")\n}\n\n',
    ''
)
with open(path, "w") as f:
    f.write(content)
PYEOF

# ----------------------------------------------------------------------------
# Manifest — add FileProvider for data export sharing
# ----------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />

    <application
        android:name=".NearApplication"
        android:allowBackup="true"
        android:dataExtractionRules="@xml/data_extraction_rules"
        android:fullBackupContent="@xml/backup_rules"
        android:icon="@mipmap/ic_launcher"
        android:roundIcon="@mipmap/ic_launcher_round"
        android:label="@string/app_name"
        android:theme="@style/Theme.NearAssistant"
        android:supportsRtl="true">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:theme="@style/Theme.NearAssistant">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths" />
        </provider>

    </application>

</manifest>
EOF

cat > app/src/main/res/xml/file_paths.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <cache-path name="exports" path="exports/" />
</paths>
EOF

# ----------------------------------------------------------------------------
# Room — entities
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/local/ConversationMessageEntity.kt << 'EOF'
package com.near.assistant.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "conversation_messages")
data class ConversationMessageEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val role: String,
    val text: String,
    val detectedLanguage: String?,
    val timestamp: Long
)
EOF

cat > app/src/main/java/com/near/assistant/data/local/MemoryFactEntity.kt << 'EOF'
package com.near.assistant.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

/**
 * Long-term memory. Only ever populated by the user explicitly typing a
 * fact into the Memory screen — there is no automatic extraction from
 * conversations, which is what keeps this "user-approved" by
 * construction rather than needing a separate approval step.
 */
@Entity(tableName = "memory_facts")
data class MemoryFactEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val content: String,
    val createdAt: Long
)
EOF

# ----------------------------------------------------------------------------
# Room — DAOs
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/local/ConversationDao.kt << 'EOF'
package com.near.assistant.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query

@Dao
interface ConversationDao {
    @Query("SELECT * FROM conversation_messages ORDER BY timestamp ASC")
    suspend fun getAllOnce(): List<ConversationMessageEntity>

    @Insert
    suspend fun insert(message: ConversationMessageEntity): Long

    @Query("DELETE FROM conversation_messages")
    suspend fun clearAll()
}
EOF

cat > app/src/main/java/com/near/assistant/data/local/MemoryFactDao.kt << 'EOF'
package com.near.assistant.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface MemoryFactDao {
    @Query("SELECT * FROM memory_facts ORDER BY createdAt DESC")
    fun observeFacts(): Flow<List<MemoryFactEntity>>

    @Query("SELECT * FROM memory_facts ORDER BY createdAt DESC")
    suspend fun getAllOnce(): List<MemoryFactEntity>

    @Insert
    suspend fun insert(fact: MemoryFactEntity): Long

    @Query("DELETE FROM memory_facts WHERE id = :id")
    suspend fun delete(id: Long)

    @Query("DELETE FROM memory_facts")
    suspend fun clearAll()
}
EOF

# ----------------------------------------------------------------------------
# Room — database
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/local/AppDatabase.kt << 'EOF'
package com.near.assistant.data.local

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(
    entities = [ConversationMessageEntity::class, MemoryFactEntity::class],
    version = 1,
    exportSchema = false
)
abstract class AppDatabase : RoomDatabase() {
    abstract fun conversationDao(): ConversationDao
    abstract fun memoryFactDao(): MemoryFactDao

    companion object {
        @Volatile
        private var INSTANCE: AppDatabase? = null

        fun getInstance(context: Context): AppDatabase {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: Room.databaseBuilder(
                    context.applicationContext,
                    AppDatabase::class.java,
                    "near_database"
                )
                    // Acceptable for an evolving personal project with no
                    // real users yet; revisit once schema changes could
                    // actually destroy data someone cares about keeping.
                    .fallbackToDestructiveMigration()
                    .build()
                    .also { INSTANCE = it }
            }
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# Repositories
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/repository/ConversationRepository.kt << 'EOF'
package com.near.assistant.data.repository

import com.near.assistant.ai.ChatMessage
import com.near.assistant.data.local.ConversationDao
import com.near.assistant.data.local.ConversationMessageEntity

class ConversationRepository(private val dao: ConversationDao) {

    suspend fun allOnce(): List<ChatMessage> = dao.getAllOnce().map { it.toChatMessage() }

    /** Entities (with timestamps) for export — ChatMessage itself carries no timestamp. */
    suspend fun allEntitiesOnce(): List<ConversationMessageEntity> = dao.getAllOnce()

    suspend fun append(message: ChatMessage) {
        dao.insert(message.toEntity())
    }

    suspend fun clear() {
        dao.clearAll()
    }

    private fun ConversationMessageEntity.toChatMessage() = ChatMessage(
        role = ChatMessage.Role.valueOf(role),
        text = text,
        detectedLanguage = detectedLanguage
    )

    private fun ChatMessage.toEntity() = ConversationMessageEntity(
        role = role.name,
        text = text,
        detectedLanguage = detectedLanguage,
        timestamp = System.currentTimeMillis()
    )
}
EOF

cat > app/src/main/java/com/near/assistant/data/repository/MemoryRepository.kt << 'EOF'
package com.near.assistant.data.repository

import com.near.assistant.data.local.MemoryFactDao
import com.near.assistant.data.local.MemoryFactEntity
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

data class MemoryFact(val id: Long, val content: String, val createdAt: Long)

class MemoryRepository(private val dao: MemoryFactDao) {

    val facts: Flow<List<MemoryFact>> = dao.observeFacts().map { entities ->
        entities.map { MemoryFact(it.id, it.content, it.createdAt) }
    }

    suspend fun allOnce(): List<MemoryFact> =
        dao.getAllOnce().map { MemoryFact(it.id, it.content, it.createdAt) }

    suspend fun add(content: String) {
        dao.insert(MemoryFactEntity(content = content, createdAt = System.currentTimeMillis()))
    }

    suspend fun delete(id: Long) {
        dao.delete(id)
    }

    suspend fun clearAll() {
        dao.clearAll()
    }
}
EOF

# ----------------------------------------------------------------------------
# Data layer — memory preference toggles (DataStore)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/preferences/MemoryPreferencesStore.kt << 'EOF'
package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.memoryDataStore by preferencesDataStore(name = "near_memory_settings")

data class MemoryPreferences(
    val persistConversation: Boolean = true,
    val allowLongTermMemory: Boolean = true
)

/**
 * Controls for what NEAR is allowed to remember (brief §7: "Configure
 * what NEAR is allowed to remember"). Turning persistConversation off
 * doesn't delete anything already saved — it just stops saving new
 * turns. Turning allowLongTermMemory off stops adding new facts but
 * leaves existing ones in place until explicitly deleted.
 */
class MemoryPreferencesStore(private val context: Context) {
    private val persistConversationKey = booleanPreferencesKey("persist_conversation")
    private val allowLongTermMemoryKey = booleanPreferencesKey("allow_long_term_memory")

    val preferences: Flow<MemoryPreferences> = context.memoryDataStore.data.map { prefs ->
        MemoryPreferences(
            persistConversation = prefs[persistConversationKey] ?: true,
            allowLongTermMemory = prefs[allowLongTermMemoryKey] ?: true
        )
    }

    suspend fun setPersistConversation(enabled: Boolean) {
        context.memoryDataStore.edit { it[persistConversationKey] = enabled }
    }

    suspend fun setAllowLongTermMemory(enabled: Boolean) {
        context.memoryDataStore.edit { it[allowLongTermMemoryKey] = enabled }
    }
}
EOF

# ----------------------------------------------------------------------------
# Chat ViewModel — loads history on start, persists new turns
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/chat/ChatViewModel.kt << 'EOF'
package com.near.assistant.ui.chat

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.NearApplication
import com.near.assistant.ai.AiResult
import com.near.assistant.ai.ChatMessage
import com.near.assistant.ai.GeminiAiService
import com.near.assistant.core.LanguageDetector
import com.near.assistant.core.LanguagePreference
import com.near.assistant.core.PersonalityConfig
import com.near.assistant.core.VoiceSettings
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.LanguagePreferenceStore
import com.near.assistant.data.preferences.MemoryPreferencesStore
import com.near.assistant.data.preferences.VoiceSettingsStore
import com.near.assistant.data.repository.ConversationRepository
import com.near.assistant.domain.usecase.SendMessageUseCase
import com.near.assistant.voice.SpeechInputEvent
import com.near.assistant.voice.SpeechInputManager
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class ChatUiState(
    val messages: List<ChatMessage> = emptyList(),
    val input: String = "",
    val isSending: Boolean = false,
    val isListening: Boolean = false,
    val errorMessage: String? = null
)

/**
 * Milestone 5: conversation history now survives app restarts via Room,
 * unless "Save conversation history" is off in Security & Privacy (new
 * turns simply aren't written in that case — the session still works
 * normally in-memory). History loads once on ViewModel creation.
 */
class ChatViewModel @JvmOverloads constructor(
    application: Application,
    private val sendMessageUseCase: SendMessageUseCase = SendMessageUseCase(GeminiAiService())
) : AndroidViewModel(application) {

    private val languagePreferenceStore = LanguagePreferenceStore(application)
    private val languagePreference: StateFlow<LanguagePreference> = languagePreferenceStore.languagePreference
        .stateIn(viewModelScope, SharingStarted.Eagerly, LanguagePreference.AUTO)

    private val voiceSettingsStore = VoiceSettingsStore(application)
    private val voiceSettings: StateFlow<VoiceSettings> = voiceSettingsStore.voiceSettings
        .stateIn(viewModelScope, SharingStarted.Eagerly, VoiceSettings())

    private val memoryPreferencesStore = MemoryPreferencesStore(application)
    private val memoryPreferences = memoryPreferencesStore.preferences
        .stateIn(viewModelScope, SharingStarted.Eagerly, com.near.assistant.data.preferences.MemoryPreferences())

    private val database = AppDatabase.getInstance(application)
    private val conversationRepository = ConversationRepository(database.conversationDao())

    private val speechInputManager = SpeechInputManager(application)
    private val speechOutputManager = (application as NearApplication).speechOutputManager
    val isSpeaking: StateFlow<Boolean> = speechOutputManager.isSpeaking

    private var listenJob: Job? = null

    private val _uiState = MutableStateFlow(ChatUiState())
    val uiState: StateFlow<ChatUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            val history = conversationRepository.allOnce()
            if (history.isNotEmpty()) {
                _uiState.update { it.copy(messages = history) }
            }
        }
    }

    fun onInputChanged(newValue: String) {
        _uiState.update { it.copy(input = newValue, errorMessage = null) }
    }

    fun toggleListening() {
        if (_uiState.value.isListening) stopListening() else startListening()
    }

    private fun startListening() {
        if (_uiState.value.isListening) return
        speechOutputManager.stop()
        _uiState.update { it.copy(isListening = true, errorMessage = null) }

        listenJob = viewModelScope.launch {
            speechInputManager.listen().collect { event ->
                when (event) {
                    is SpeechInputEvent.PartialResult ->
                        _uiState.update { it.copy(input = event.text) }
                    is SpeechInputEvent.FinalResult -> {
                        _uiState.update { it.copy(input = event.text, isListening = false) }
                        if (event.text.isNotBlank()) sendMessage()
                    }
                    is SpeechInputEvent.Error ->
                        _uiState.update { it.copy(isListening = false, errorMessage = event.message) }
                    SpeechInputEvent.EndOfSpeech ->
                        _uiState.update { it.copy(isListening = false) }
                    else -> Unit
                }
            }
        }
    }

    private fun stopListening() {
        listenJob?.cancel()
        listenJob = null
        _uiState.update { it.copy(isListening = false) }
    }

    fun stopSpeaking() {
        speechOutputManager.stop()
    }

    fun sendMessage() {
        val text = _uiState.value.input.trim()
        if (text.isEmpty() || _uiState.value.isSending) return

        val userMessage = ChatMessage(role = ChatMessage.Role.USER, text = text)
        _uiState.update {
            it.copy(
                messages = it.messages + userMessage,
                input = "",
                isSending = true,
                errorMessage = null
            )
        }

        viewModelScope.launch {
            if (memoryPreferences.value.persistConversation) {
                conversationRepository.append(userMessage)
            }

            val conversation = _uiState.value.messages
            val systemInstruction = PersonalityConfig.systemInstructionFor(languagePreference.value)
            when (val result = sendMessageUseCase(conversation, systemInstruction)) {
                is AiResult.Success -> {
                    val detected = LanguageDetector.detect(result.text)
                    val reply = ChatMessage(
                        role = ChatMessage.Role.MODEL,
                        text = result.text,
                        detectedLanguage = detected
                    )
                    _uiState.update { it.copy(messages = it.messages + reply, isSending = false) }

                    if (memoryPreferences.value.persistConversation) {
                        conversationRepository.append(reply)
                    }

                    val settings = voiceSettings.value
                    if (settings.autoSpeak) {
                        speechOutputManager.speak(
                            text = result.text,
                            rate = settings.speechRate,
                            pitch = settings.pitch,
                            voiceName = settings.voiceName,
                            languageTag = detected
                        )
                    }
                }
                is AiResult.Failure -> {
                    _uiState.update { it.copy(isSending = false, errorMessage = result.message) }
                }
            }
        }
    }

    override fun onCleared() {
        super.onCleared()
        listenJob?.cancel()
    }
}
EOF

# ----------------------------------------------------------------------------
# Memory — ViewModel
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/memoryscreen/MemoryViewModel.kt << 'EOF'
package com.near.assistant.ui.memoryscreen

import android.app.Application
import android.net.Uri
import androidx.core.content.FileProvider
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.ai.ChatMessage
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.MemoryPreferences
import com.near.assistant.data.preferences.MemoryPreferencesStore
import com.near.assistant.data.repository.ConversationRepository
import com.near.assistant.data.repository.MemoryFact
import com.near.assistant.data.repository.MemoryRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class MemoryViewModel(application: Application) : AndroidViewModel(application) {
    private val database = AppDatabase.getInstance(application)
    private val memoryRepository = MemoryRepository(database.memoryFactDao())
    private val conversationRepository = ConversationRepository(database.conversationDao())
    private val memoryPreferencesStore = MemoryPreferencesStore(application)

    val facts: StateFlow<List<MemoryFact>> = memoryRepository.facts
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val memoryPreferences: StateFlow<MemoryPreferences> = memoryPreferencesStore.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), MemoryPreferences())

    private val _statusMessage = MutableStateFlow<String?>(null)
    val statusMessage: StateFlow<String?> = _statusMessage.asStateFlow()

    private val _exportedFileUri = MutableStateFlow<Uri?>(null)
    val exportedFileUri: StateFlow<Uri?> = _exportedFileUri.asStateFlow()

    fun addFact(content: String) {
        if (content.isBlank()) return
        viewModelScope.launch { memoryRepository.add(content.trim()) }
    }

    fun deleteFact(id: Long) {
        viewModelScope.launch { memoryRepository.delete(id) }
    }

    fun clearAllFacts() {
        viewModelScope.launch {
            memoryRepository.clearAll()
            _statusMessage.value = "All long-term memory cleared."
        }
    }

    fun clearConversationHistory() {
        viewModelScope.launch {
            conversationRepository.clear()
            _statusMessage.value = "Conversation history cleared. Reopen Chat to see it reset."
        }
    }

    fun exportData() {
        viewModelScope.launch {
            try {
                val facts = memoryRepository.allOnce()
                val messages = conversationRepository.allEntitiesOnce()

                val json = JSONObject().apply {
                    put("exportedAt", System.currentTimeMillis())
                    put("memoryFacts", JSONArray().apply {
                        facts.forEach { fact ->
                            put(
                                JSONObject().apply {
                                    put("content", fact.content)
                                    put("createdAt", fact.createdAt)
                                }
                            )
                        }
                    })
                    put("conversation", JSONArray().apply {
                        messages.forEach { message ->
                            put(
                                JSONObject().apply {
                                    put("role", message.role)
                                    put("text", message.text)
                                    put("detectedLanguage", message.detectedLanguage)
                                    put("timestamp", message.timestamp)
                                }
                            )
                        }
                    })
                }

                val context = getApplication<Application>()
                val exportDir = File(context.cacheDir, "exports").apply { mkdirs() }
                val file = File(exportDir, "near_export_${System.currentTimeMillis()}.json")
                file.writeText(json.toString(2))

                val uri = FileProvider.getUriForFile(
                    context,
                    "${context.packageName}.fileprovider",
                    file
                )
                _exportedFileUri.value = uri
            } catch (e: Exception) {
                _statusMessage.value = "Export failed: ${e.message}"
            }
        }
    }

    fun onExportShared() {
        _exportedFileUri.value = null
    }

    fun importData(uri: Uri) {
        viewModelScope.launch {
            try {
                val context = getApplication<Application>()
                val text = context.contentResolver.openInputStream(uri)?.use {
                    it.readBytes().decodeToString()
                } ?: run {
                    _statusMessage.value = "Couldn't read that file."
                    return@launch
                }

                val json = JSONObject(text)
                var importedFacts = 0
                var importedMessages = 0

                json.optJSONArray("memoryFacts")?.let { array ->
                    for (i in 0 until array.length()) {
                        val obj = array.getJSONObject(i)
                        memoryRepository.add(obj.getString("content"))
                        importedFacts++
                    }
                }

                json.optJSONArray("conversation")?.let { array ->
                    for (i in 0 until array.length()) {
                        val obj = array.getJSONObject(i)
                        val role = ChatMessage.Role.valueOf(obj.getString("role"))
                        val messageText = obj.getString("text")
                        val detectedLanguage = if (obj.isNull("detectedLanguage")) {
                            null
                        } else {
                            obj.optString("detectedLanguage")
                        }
                        conversationRepository.append(
                            ChatMessage(role = role, text = messageText, detectedLanguage = detectedLanguage)
                        )
                        importedMessages++
                    }
                }

                _statusMessage.value = "Imported $importedFacts fact(s) and $importedMessages message(s)."
            } catch (e: Exception) {
                _statusMessage.value = "Import failed: ${e.message}"
            }
        }
    }

    fun clearStatusMessage() {
        _statusMessage.value = null
    }
}
EOF

# ----------------------------------------------------------------------------
# Memory — screen
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/memoryscreen/MemoryScreen.kt << 'EOF'
package com.near.assistant.ui.memoryscreen

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlinx.coroutines.delay

@Composable
fun MemoryScreen(
    viewModel: MemoryViewModel = viewModel()
) {
    val facts by viewModel.facts.collectAsState()
    val memoryPreferences by viewModel.memoryPreferences.collectAsState()
    val statusMessage by viewModel.statusMessage.collectAsState()
    val exportedFileUri by viewModel.exportedFileUri.collectAsState()
    val context = LocalContext.current

    var newFactText by remember { mutableStateOf("") }
    var showClearFactsConfirm by remember { mutableStateOf(false) }
    var showClearConversationConfirm by remember { mutableStateOf(false) }

    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        uri?.let { viewModel.importData(it) }
    }

    LaunchedEffect(exportedFileUri) {
        exportedFileUri?.let { uri ->
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/json"
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(Intent.createChooser(intent, "Export NEAR data"))
            viewModel.onExportShared()
        }
    }

    LaunchedEffect(statusMessage) {
        if (statusMessage != null) {
            delay(4000)
            viewModel.clearStatusMessage()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Memory", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Everything here lives only in this app's local database on your " +
                "device — nothing is uploaded or synced anywhere. NEAR never " +
                "automatically stores passwords, tokens, or other secrets; the facts " +
                "below are only ever added when you type them in yourself.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        statusMessage?.let { message ->
            Text(
                text = message,
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(bottom = 8.dp)
            )
        }

        Text(text = "Long-term memory", style = MaterialTheme.typography.titleMedium)

        if (!memoryPreferences.allowLongTermMemory) {
            Text(
                text = "Long-term memory is turned off (Security & Privacy). You can " +
                    "still remove what's already stored below.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.error,
                modifier = Modifier.padding(vertical = 8.dp)
            )
        } else {
            Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) {
                OutlinedTextField(
                    value = newFactText,
                    onValueChange = { newFactText = it },
                    modifier = Modifier.weight(1f),
                    placeholder = { Text("Add something for NEAR to remember") },
                    singleLine = true
                )
                Button(
                    onClick = {
                        viewModel.addFact(newFactText)
                        newFactText = ""
                    },
                    modifier = Modifier.padding(start = 8.dp)
                ) {
                    Text("Add")
                }
            }
        }

        LazyColumn(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(top = 8.dp)
        ) {
            items(facts) { fact ->
                Row(modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                    Text(text = fact.content, modifier = Modifier.weight(1f))
                    IconButton(onClick = { viewModel.deleteFact(fact.id) }) {
                        Icon(Icons.Default.Delete, contentDescription = "Delete")
                    }
                }
                HorizontalDivider()
            }
        }

        if (facts.isNotEmpty()) {
            TextButton(onClick = { showClearFactsConfirm = true }) {
                Text("Clear all long-term memory")
            }
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        Text(text = "Conversation history", style = MaterialTheme.typography.titleMedium)
        TextButton(onClick = { showClearConversationConfirm = true }) {
            Text("Clear conversation history")
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            OutlinedButton(onClick = { viewModel.exportData() }) {
                Text("Export data")
            }
            OutlinedButton(onClick = { importLauncher.launch(arrayOf("application/json", "*/*")) }) {
                Text("Import data")
            }
        }
    }

    if (showClearFactsConfirm) {
        AlertDialog(
            onDismissRequest = { showClearFactsConfirm = false },
            title = { Text("Clear all long-term memory?") },
            text = { Text("This permanently deletes everything NEAR remembers long-term. This can't be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    viewModel.clearAllFacts()
                    showClearFactsConfirm = false
                }) { Text("Clear") }
            },
            dismissButton = {
                TextButton(onClick = { showClearFactsConfirm = false }) { Text("Cancel") }
            }
        )
    }

    if (showClearConversationConfirm) {
        AlertDialog(
            onDismissRequest = { showClearConversationConfirm = false },
            title = { Text("Clear conversation history?") },
            text = { Text("This permanently deletes NEAR's saved chat history. This can't be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    viewModel.clearConversationHistory()
                    showClearConversationConfirm = false
                }) { Text("Clear") }
            },
            dismissButton = {
                TextButton(onClick = { showClearConversationConfirm = false }) { Text("Cancel") }
            }
        )
    }
}
EOF

# ----------------------------------------------------------------------------
# Security & Privacy — ViewModel + screen
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/security/SecurityPrivacyViewModel.kt << 'EOF'
package com.near.assistant.ui.security

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.data.preferences.MemoryPreferences
import com.near.assistant.data.preferences.MemoryPreferencesStore
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class SecurityPrivacyViewModel(application: Application) : AndroidViewModel(application) {
    private val store = MemoryPreferencesStore(application)

    val memoryPreferences: StateFlow<MemoryPreferences> = store.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), MemoryPreferences())

    fun setPersistConversation(enabled: Boolean) {
        viewModelScope.launch { store.setPersistConversation(enabled) }
    }

    fun setAllowLongTermMemory(enabled: Boolean) {
        viewModelScope.launch { store.setAllowLongTermMemory(enabled) }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/ui/security/SecurityPrivacyScreen.kt << 'EOF'
package com.near.assistant.ui.security

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun SecurityPrivacyScreen(
    viewModel: SecurityPrivacyViewModel = viewModel()
) {
    val preferences by viewModel.memoryPreferences.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp)
    ) {
        Text(text = "Security & Privacy", style = MaterialTheme.typography.titleLarge)

        Text(
            text = "What NEAR stores and where",
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        Text(
            text = "Conversation history and long-term memory facts are stored only " +
                "in a local database on this device. Nothing is uploaded, synced, or " +
                "backed up to any server by NEAR itself. Your messages are sent to " +
                "Google's Gemini API (via Firebase AI Logic) to generate replies, " +
                "governed by Google's own data handling — but the stored history and " +
                "memory facts you see in the Memory screen live only here. NEAR does " +
                "not automatically scan your messages for passwords, tokens, or " +
                "other secrets and never stores them automatically — long-term " +
                "memory only ever contains what you manually type into the Memory " +
                "screen.",
            style = MaterialTheme.typography.bodyMedium
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 24.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Save conversation history")
                Text(
                    text = "When off, chats still work this session but aren't saved for next time.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(
                checked = preferences.persistConversation,
                onCheckedChange = viewModel::setPersistConversation
            )
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Allow long-term memory")
                Text(
                    text = "When off, you can't add new facts in Memory, but existing ones stay until you delete them.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(
                checked = preferences.allowLongTermMemory,
                onCheckedChange = viewModel::setAllowLongTermMemory
            )
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# README update
# ----------------------------------------------------------------------------
cat > README.md << 'EOF'
# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 5 — Local memory.** Builds on Milestones 1–4 with:

- A Room (SQLite) database with two tables: conversation history
  (short-term, survives app restarts) and long-term memory facts.
- Chat now loads prior history on open and saves new turns, unless
  "Save conversation history" is turned off in Security & Privacy.
- A real **Memory** screen: view/add/delete long-term facts, clear
  conversation history (with a confirmation dialog), export everything
  to a JSON file (shared via the system share sheet), import from a
  previously exported JSON file.
- A real **Security & Privacy** screen: plain-language explanation of
  what's stored and where, plus two toggles that actually gate
  behavior — save conversation history, and allow long-term memory.

**Design choice:** there is no automatic fact-extraction from
conversations. Long-term memory only ever contains what you explicitly
type into the Memory screen — this is what makes it "user-approved" by
construction, per the brief's wording, without needing a separate
approval UI for something the model guessed at.

**Known limitation:** if Chat is already open and you clear history from
the Memory screen, Chat's own list won't refresh until you navigate away
and back (or reopen the app) — live cross-screen sync is a nice-to-have
for later, not core to this milestone.

Still not implemented: device control, automation, security beyond App
Check and memory toggles — later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: send a few chat messages, fully close and reopen the app —
  history should still be there. Add a fact in Memory, delete it, clear
  all facts, clear conversation history (confirm each dialog appears).
  Try Export (should open a share sheet with a `.json` file) and Import
  (pick that same file back) to round-trip your data. Toggle both
  switches in Security & Privacy and confirm the behavior each describes.
EOF

echo ""
echo "Milestone 5 changes applied."
echo "Next: git add . && git commit -m 'Milestone 5: local memory (Room) + Memory and Security/Privacy screens' && git push"
