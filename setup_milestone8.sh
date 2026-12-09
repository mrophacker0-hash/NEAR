#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 8 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone8.sh
#   git add .
#   git commit -m "Milestone 8: accessibility-based screen automation"
#   git push
#
# What this adds:
#   - NearAccessibilityService: reads the screen's node tree and can tap
#     an element by its visible text, type into a field, scroll, and go
#     back. Must be enabled manually in Android Settings — no app can
#     self-enable this, by design.
#   - Five new Action Engine actions: tap_element, type_text,
#     scroll_screen, go_back, read_screen — gated behind a master
#     "Allow automation" toggle (off by default) PLUS the Accessibility
#     Service actually being connected.
#   - GeminiAiService now chains up to 6 function calls per user message
#     instead of just one, so "open YouTube and search for X" can
#     actually complete as a single request — bounded so it can't run
#     away, and it still stops immediately if a sensitive action (a call)
#     needs confirmation mid-chain.
#   - A real Automation screen: the master toggle, Accessibility Service
#     connection status with a direct link to enable it, and a
#     persisted action history log (brief: "Action history").
#
# Honest limitations, stated plainly rather than oversold:
#   - Secure screens, banking apps, games, and apps with anti-automation
#     protections can and do block this. NEAR reports failure rather
#     than pretending something worked.
#   - Scrolling only works on standard scrollable containers (RecyclerView,
#     ScrollView, etc.) via the accessibility scroll action — there's no
#     gesture-based swipe fallback this milestone, so custom-rendered
#     content that doesn't expose a scroll action won't respond.
#   - No background/always-on automation and no wake word — everything
#     here is still triggered by an explicit chat message, consistent
#     with every earlier milestone's scope decisions.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 8 changes..."

mkdir -p app/src/main/java/com/near/assistant/accessibility
mkdir -p app/src/main/java/com/near/assistant/automation
mkdir -p app/src/main/res/xml

# ----------------------------------------------------------------------------
# App build file — version bump only, no new dependencies needed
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
        versionCode = 8
        versionName = "0.8.0-milestone8"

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

    implementation(libs.kotlinx.serialization.json)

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
# Strings — add the Accessibility Service description shown in system
# Settings
# ----------------------------------------------------------------------------
cat > app/src/main/res/values/strings.xml << 'EOF'
<resources>
    <string name="app_name">NEAR</string>
    <string name="accessibility_service_description">Lets NEAR read what\'s on screen and tap, scroll, or type when you ask it to automate something. Turn this off anytime here or in NEAR\'s Automation screen.</string>
</resources>
EOF

# ----------------------------------------------------------------------------
# Accessibility service config
# ----------------------------------------------------------------------------
cat > app/src/main/res/xml/accessibility_service_config.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<accessibility-service xmlns:android="http://schemas.android.com/apk/res/android"
    android:accessibilityEventTypes="typeAllMask"
    android:accessibilityFeedbackType="feedbackGeneric"
    android:accessibilityFlags="flagDefault|flagReportViewIds|flagRetrieveInteractiveWindows"
    android:canRetrieveWindowContent="true"
    android:canPerformGestures="true"
    android:description="@string/accessibility_service_description"
    android:notificationTimeout="100" />
EOF

# ----------------------------------------------------------------------------
# Manifest — register the Accessibility Service
# ----------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <uses-permission android:name="android.permission.READ_CONTACTS" />

    <queries>
        <intent>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent>
    </queries>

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

        <service
            android:name=".accessibility.NearAccessibilityService"
            android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE"
            android:exported="true">
            <intent-filter>
                <action android:name="android.accessibilityservice.AccessibilityService" />
            </intent-filter>
            <meta-data
                android:name="android.accessibilityservice"
                android:resource="@xml/accessibility_service_config" />
        </service>

    </application>

</manifest>
EOF

# ----------------------------------------------------------------------------
# Accessibility — the service itself: raw node-tree reading and actions
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/accessibility/NearAccessibilityService.kt << 'EOF'
package com.near.assistant.accessibility

import android.accessibilityservice.AccessibilityService
import android.os.Bundle
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * The raw accessibility capability: reading the current screen's node
 * tree and performing tap/type/scroll/back actions on it. Holds no
 * automation policy itself (that's ScreenAutomator's job) — just the
 * mechanics. Must be enabled manually in system Settings; there is no
 * programmatic way to self-enable an AccessibilityService, by Android
 * design.
 */
class NearAccessibilityService : AccessibilityService() {

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Milestone 8 reads the tree on demand per action rather than
        // reacting continuously to every event — there's no
        // long-running autonomous loop yet that would need live event
        // monitoring.
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }

    fun tapNode(matchText: String): Boolean {
        val root = rootInActiveWindow ?: return false
        val node = findNodeRecursive(root, matchText.lowercase()) ?: return false

        var target: AccessibilityNodeInfo? = node
        var depth = 0
        while (target != null && !target.isClickable && depth < 6) {
            target = target.parent
            depth++
        }
        return target?.performAction(AccessibilityNodeInfo.ACTION_CLICK) ?: false
    }

    fun typeIntoFocusedOrHinted(text: String, targetHint: String?): Boolean {
        val root = rootInActiveWindow ?: return false
        val target = if (targetHint != null) {
            findEditableByHint(root, targetHint.lowercase())
        } else {
            findFirstEditable(root)
        } ?: return false

        val arguments = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        }
        return target.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, arguments)
    }

    fun scrollScreen(direction: String): Boolean {
        val root = rootInActiveWindow ?: return false
        val scrollable = findScrollableNode(root) ?: return false
        val action = if (direction == "up" || direction == "left") {
            AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
        } else {
            AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
        }
        return scrollable.performAction(action)
    }

    fun goBack(): Boolean = performGlobalAction(GLOBAL_ACTION_BACK)

    fun readScreenSummary(): String {
        val root = rootInActiveWindow ?: return "Nothing accessible on screen right now."
        val lines = mutableListOf<String>()
        collectSummary(root, lines, maxItems = 25)
        return if (lines.isEmpty()) {
            "No readable text or controls found on this screen."
        } else {
            lines.joinToString("\n")
        }
    }

    private fun findNodeRecursive(node: AccessibilityNodeInfo, query: String): AccessibilityNodeInfo? {
        val text = node.text?.toString()?.lowercase().orEmpty()
        val desc = node.contentDescription?.toString()?.lowercase().orEmpty()
        if (text.contains(query) || desc.contains(query)) return node

        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            val found = findNodeRecursive(child, query)
            if (found != null) return found
        }
        return null
    }

    private fun findFirstEditable(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        if (node.isEditable) return node
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            val found = findFirstEditable(child)
            if (found != null) return found
        }
        return null
    }

    private fun findEditableByHint(node: AccessibilityNodeInfo, hint: String): AccessibilityNodeInfo? {
        if (node.isEditable) {
            val nodeHint = node.hintText?.toString()?.lowercase().orEmpty()
            val desc = node.contentDescription?.toString()?.lowercase().orEmpty()
            if (nodeHint.contains(hint) || desc.contains(hint)) return node
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            val found = findEditableByHint(child, hint)
            if (found != null) return found
        }
        return findFirstEditable(node)
    }

    private fun findScrollableNode(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        if (node.isScrollable) return node
        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            val found = findScrollableNode(child)
            if (found != null) return found
        }
        return null
    }

    private fun collectSummary(node: AccessibilityNodeInfo, lines: MutableList<String>, maxItems: Int) {
        if (lines.size >= maxItems) return
        val label = node.text?.toString() ?: node.contentDescription?.toString()
        if (!label.isNullOrBlank()) {
            val kind = when {
                node.isEditable -> "field"
                node.isClickable -> "button"
                else -> "text"
            }
            lines.add("[$kind] $label")
        }
        for (i in 0 until node.childCount) {
            if (lines.size >= maxItems) return
            val child = node.getChild(i) ?: continue
            collectSummary(child, lines, maxItems)
        }
    }

    companion object {
        var instance: NearAccessibilityService? = null
            private set
    }
}
EOF

# ----------------------------------------------------------------------------
# Automation — orchestration: gates every call, logs every attempt
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/automation/ScreenAutomator.kt << 'EOF'
package com.near.assistant.automation

import com.near.assistant.accessibility.NearAccessibilityService
import com.near.assistant.data.preferences.AutomationPreferences
import com.near.assistant.data.repository.AutomationLogRepository
import com.near.assistant.domain.model.ActionOutcome

/**
 * Orchestrates screen automation: gates every call behind the user's
 * automation toggle (off by default), checks the Accessibility Service
 * is actually connected (only enableable manually in system Settings —
 * see the Automation screen), delegates the real work to
 * NearAccessibilityService, and logs every attempt (brief: "Action
 * history"). Never claims success when nothing could be found to act on.
 */
class ScreenAutomator(
    private val automationPreferences: AutomationPreferences,
    private val automationLogRepository: AutomationLogRepository
) {
    private fun gate(): ActionOutcome? {
        if (!automationPreferences.isEnabled()) {
            return ActionOutcome.Failure(
                "Automation is turned off. Enable it on the Automation screen first."
            )
        }
        if (NearAccessibilityService.instance == null) {
            return ActionOutcome.Failure(
                "NEAR's Accessibility Service isn't enabled in system Settings. " +
                    "Enable it from the Automation screen, then try again."
            )
        }
        return null
    }

    suspend fun tap(matchText: String): ActionOutcome {
        gate()?.let { return logAndReturn("Tap \"$matchText\"", it) }
        val success = NearAccessibilityService.instance?.tapNode(matchText) ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Tapped \"$matchText\".")
        } else {
            ActionOutcome.Failure("Couldn't find or tap anything matching \"$matchText\" on screen.")
        }
        return logAndReturn("Tap \"$matchText\"", outcome)
    }

    suspend fun typeText(text: String, targetHint: String?): ActionOutcome {
        gate()?.let { return logAndReturn("Type \"$text\"", it) }
        val success = NearAccessibilityService.instance?.typeIntoFocusedOrHinted(text, targetHint) ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Typed \"$text\".")
        } else {
            ActionOutcome.Failure("Couldn't find a text field to type into.")
        }
        return logAndReturn("Type \"$text\"", outcome)
    }

    suspend fun scroll(direction: String): ActionOutcome {
        gate()?.let { return logAndReturn("Scroll $direction", it) }
        val success = NearAccessibilityService.instance?.scrollScreen(direction) ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Scrolled $direction.")
        } else {
            ActionOutcome.Failure("Couldn't find a scrollable area on this screen.")
        }
        return logAndReturn("Scroll $direction", outcome)
    }

    suspend fun goBack(): ActionOutcome {
        gate()?.let { return logAndReturn("Go back", it) }
        val success = NearAccessibilityService.instance?.goBack() ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Went back.")
        } else {
            ActionOutcome.Failure("Couldn't go back.")
        }
        return logAndReturn("Go back", outcome)
    }

    suspend fun readScreen(): ActionOutcome {
        gate()?.let { return logAndReturn("Read screen", it) }
        val summary = NearAccessibilityService.instance?.readScreenSummary()
            ?: return logAndReturn("Read screen", ActionOutcome.Failure("Couldn't read the screen."))
        return logAndReturn("Read screen", ActionOutcome.Success(summary))
    }

    private suspend fun logAndReturn(description: String, outcome: ActionOutcome): ActionOutcome {
        automationLogRepository.log(description, outcome is ActionOutcome.Success)
        return outcome
    }
}
EOF

# ----------------------------------------------------------------------------
# Data layer — plain SharedPreferences for the one flag the (synchronous
# at the time this was written, now suspend) Action Engine needs
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/preferences/AutomationPreferences.kt << 'EOF'
package com.near.assistant.data.preferences

import android.content.Context

/**
 * Deliberately plain SharedPreferences rather than DataStore, unlike
 * every other preference in this app: this flag is read directly from
 * the Action Engine, and a single synchronous boolean read is a
 * reasonable, deliberate exception to the DataStore pattern used
 * elsewhere for reactive, UI-bound settings.
 */
class AutomationPreferences(context: Context) {
    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isEnabled(): Boolean = prefs.getBoolean(KEY_ENABLED, false)

    fun setEnabled(enabled: Boolean) {
        prefs.edit().putBoolean(KEY_ENABLED, enabled).apply()
    }

    companion object {
        private const val PREFS_NAME = "near_automation_prefs"
        private const val KEY_ENABLED = "automation_enabled"
    }
}
EOF

# ----------------------------------------------------------------------------
# Room — automation action history (brief: "Action history")
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/local/AutomationLogEntity.kt << 'EOF'
package com.near.assistant.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "automation_log")
data class AutomationLogEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val description: String,
    val success: Boolean,
    val timestamp: Long
)
EOF

cat > app/src/main/java/com/near/assistant/data/local/AutomationLogDao.kt << 'EOF'
package com.near.assistant.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface AutomationLogDao {
    @Query("SELECT * FROM automation_log ORDER BY timestamp DESC LIMIT 50")
    fun observeRecent(): Flow<List<AutomationLogEntity>>

    @Insert
    suspend fun insert(entry: AutomationLogEntity): Long

    @Query("DELETE FROM automation_log")
    suspend fun clearAll()
}
EOF

cat > app/src/main/java/com/near/assistant/data/local/AppDatabase.kt << 'EOF'
package com.near.assistant.data.local

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(
    entities = [
        ConversationMessageEntity::class,
        MemoryFactEntity::class,
        AutomationLogEntity::class
    ],
    version = 2,
    exportSchema = false
)
abstract class AppDatabase : RoomDatabase() {
    abstract fun conversationDao(): ConversationDao
    abstract fun memoryFactDao(): MemoryFactDao
    abstract fun automationLogDao(): AutomationLogDao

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

cat > app/src/main/java/com/near/assistant/data/repository/AutomationLogRepository.kt << 'EOF'
package com.near.assistant.data.repository

import com.near.assistant.data.local.AutomationLogDao
import com.near.assistant.data.local.AutomationLogEntity
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

data class AutomationLogItem(val description: String, val success: Boolean, val timestamp: Long)

class AutomationLogRepository(private val dao: AutomationLogDao) {

    val recentEntries: Flow<List<AutomationLogItem>> = dao.observeRecent().map { entities ->
        entities.map { AutomationLogItem(it.description, it.success, it.timestamp) }
    }

    suspend fun log(description: String, success: Boolean) {
        dao.insert(
            AutomationLogEntity(
                description = description,
                success = success,
                timestamp = System.currentTimeMillis()
            )
        )
    }

    suspend fun clear() {
        dao.clearAll()
    }
}
EOF

# ----------------------------------------------------------------------------
# Domain — five new actions
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/domain/model/NearAction.kt << 'EOF'
package com.near.assistant.domain.model

/**
 * Structured, typed actions the Action Engine can execute (brief §15).
 * Gemini can only ever request one of these by name and arguments via
 * function calling — it never executes anything directly.
 *
 * PlaceCall is the one sensitive action (brief: calls need confirmation)
 * — handled specially in GeminiAiService. The five automation actions
 * (TapElement, TypeText, ScrollScreen, GoBack, ReadScreen) are gated
 * behind a master "Allow automation" toggle plus the Accessibility
 * Service actually being connected, enforced in ScreenAutomator.
 */
sealed interface NearAction {
    data class OpenApp(val appName: String) : NearAction
    data class OpenSettings(val target: String) : NearAction
    data class OpenWebsite(val url: String) : NearAction
    data class WebSearch(val query: String) : NearAction
    data class CreateAlarm(val hour: Int, val minute: Int, val label: String?) : NearAction
    data class PlaceCall(val contactName: String) : NearAction
    data class TapElement(val matchText: String) : NearAction
    data class TypeText(val text: String, val targetHint: String?) : NearAction
    data class ScrollScreen(val direction: String) : NearAction
    data object GoBack : NearAction
    data object ReadScreen : NearAction
}

sealed interface ActionOutcome {
    data class Success(val message: String) : ActionOutcome
    data class Failure(val message: String) : ActionOutcome
}

/** Result of looking up a contact name against the Contacts provider. */
sealed interface ContactResolution {
    data class Found(val name: String, val phoneNumber: String) : ContactResolution
    data class Ambiguous(val candidates: List<String>) : ContactResolution
    data object NotFound : ContactResolution
    data object PermissionMissing : ContactResolution
}

/** A call awaiting the user's explicit in-app confirmation before dialing. */
data class PendingConfirmation(
    val action: NearAction.PlaceCall,
    val contactName: String,
    val phoneNumber: String
)
EOF

# ----------------------------------------------------------------------------
# Domain — validator gets the five new cases; executor.execute becomes
# suspend (needed so logging to Room doesn't require runBlocking)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/domain/action/ActionValidator.kt << 'EOF'
package com.near.assistant.domain.action

import com.near.assistant.domain.model.NearAction

/** Returns null if the action is valid, or an error message if not. */
object ActionValidator {

    private val ALLOWED_SETTINGS_TARGETS = setOf(
        "wifi", "bluetooth", "display", "sound", "battery", "location", "app_settings"
    )
    private val ALLOWED_SCROLL_DIRECTIONS = setOf("up", "down", "left", "right")

    fun validate(action: NearAction): String? = when (action) {
        is NearAction.OpenApp ->
            if (action.appName.isBlank()) "No app name given." else null
        is NearAction.OpenSettings ->
            if (action.target !in ALLOWED_SETTINGS_TARGETS) {
                "Unknown settings target: ${action.target}"
            } else {
                null
            }
        is NearAction.OpenWebsite ->
            if (action.url.isBlank()) "No URL given." else null
        is NearAction.WebSearch ->
            if (action.query.isBlank()) "No search query given." else null
        is NearAction.CreateAlarm -> when {
            action.hour !in 0..23 -> "Hour must be between 0 and 23."
            action.minute !in 0..59 -> "Minute must be between 0 and 59."
            else -> null
        }
        is NearAction.PlaceCall ->
            if (action.contactName.isBlank()) "No contact name given." else null
        is NearAction.TapElement ->
            if (action.matchText.isBlank()) "No element text given." else null
        is NearAction.TypeText ->
            if (action.text.isBlank()) "No text given to type." else null
        is NearAction.ScrollScreen ->
            if (action.direction !in ALLOWED_SCROLL_DIRECTIONS) {
                "Direction must be up, down, left, or right."
            } else {
                null
            }
        NearAction.GoBack -> null
        NearAction.ReadScreen -> null
    }
}
EOF

cat > app/src/main/java/com/near/assistant/domain/action/ActionExecutor.kt << 'EOF'
package com.near.assistant.domain.action

import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction

interface ActionExecutor {
    suspend fun execute(action: NearAction): ActionOutcome

    /** Resolves a contact name for a pending call — does NOT dial anything. */
    fun resolveCall(contactName: String): ContactResolution
}
EOF

# ----------------------------------------------------------------------------
# Device layer — wire the five new actions into AndroidActionExecutor
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/device/AndroidActionExecutor.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import com.near.assistant.automation.ScreenAutomator
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.AutomationPreferences
import com.near.assistant.data.repository.AutomationLogRepository
import com.near.assistant.domain.action.ActionExecutor
import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction

class AndroidActionExecutor(context: Context) : ActionExecutor {
    private val appLauncher = AppLauncher(context)
    private val settingsLauncher = SettingsLauncher(context)
    private val webLauncher = WebLauncher(context)
    private val alarmLauncher = AlarmLauncher(context)
    private val contactResolver = ContactResolver(context)
    private val screenAutomator = ScreenAutomator(
        AutomationPreferences(context),
        AutomationLogRepository(AppDatabase.getInstance(context).automationLogDao())
    )

    override suspend fun execute(action: NearAction): ActionOutcome = when (action) {
        is NearAction.OpenApp ->
            if (appLauncher.launch(action.appName)) {
                ActionOutcome.Success("Opened ${action.appName}.")
            } else {
                ActionOutcome.Failure("Couldn't find an app matching \"${action.appName}\".")
            }
        is NearAction.OpenSettings ->
            if (settingsLauncher.open(action.target)) {
                ActionOutcome.Success("Opened ${action.target} settings.")
            } else {
                ActionOutcome.Failure("Couldn't open that settings screen.")
            }
        is NearAction.OpenWebsite ->
            if (webLauncher.openUrl(action.url)) {
                ActionOutcome.Success("Opened ${action.url}.")
            } else {
                ActionOutcome.Failure("Couldn't open that website.")
            }
        is NearAction.WebSearch ->
            if (webLauncher.search(action.query)) {
                ActionOutcome.Success("Searched for \"${action.query}\".")
            } else {
                ActionOutcome.Failure("Couldn't perform that search.")
            }
        is NearAction.CreateAlarm ->
            if (alarmLauncher.createAlarm(action.hour, action.minute, action.label)) {
                val minuteStr = action.minute.toString().padStart(2, '0')
                ActionOutcome.Success("Opened the alarm screen for ${action.hour}:$minuteStr.")
            } else {
                ActionOutcome.Failure("Couldn't open the alarm screen.")
            }
        is NearAction.PlaceCall ->
            // Calls must go through resolveCall() + an in-app confirmation
            // first; this path is a defensive fallback that should never
            // actually be reached (see GeminiAiService).
            ActionOutcome.Failure("Calls require confirmation first.")
        is NearAction.TapElement -> screenAutomator.tap(action.matchText)
        is NearAction.TypeText -> screenAutomator.typeText(action.text, action.targetHint)
        is NearAction.ScrollScreen -> screenAutomator.scroll(action.direction)
        NearAction.GoBack -> screenAutomator.goBack()
        NearAction.ReadScreen -> screenAutomator.readScreen()
    }

    override fun resolveCall(contactName: String): ContactResolution {
        if (!contactResolver.hasPermission()) return ContactResolution.PermissionMissing
        val matches = contactResolver.search(contactName)
        return when {
            matches.isEmpty() -> ContactResolution.NotFound
            matches.size == 1 -> ContactResolution.Found(matches[0].first, matches[0].second)
            else -> ContactResolution.Ambiguous(matches.map { "${it.first} (${it.second})" })
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# AI layer — five new FunctionDeclarations, bounded multi-step loop
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ai/GeminiAiService.kt << 'EOF'
package com.near.assistant.ai

import com.google.firebase.Firebase
import com.google.firebase.ai.ai
import com.google.firebase.ai.type.Content
import com.google.firebase.ai.type.FunctionCallPart
import com.google.firebase.ai.type.FunctionDeclaration
import com.google.firebase.ai.type.FunctionResponsePart
import com.google.firebase.ai.type.GenerativeBackend
import com.google.firebase.ai.type.Schema
import com.google.firebase.ai.type.Tool
import com.google.firebase.ai.type.content
import com.near.assistant.domain.action.ActionExecutor
import com.near.assistant.domain.action.ActionValidator
import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction
import com.near.assistant.domain.model.PendingConfirmation
import kotlinx.coroutines.CancellationException
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonPrimitive

/**
 * Talks to Gemini through Firebase AI Logic, with function calling wired
 * to NEAR's Action Engine (brief §15): Gemini can only ever REQUEST an
 * action by name and typed arguments via a declared Tool — it never
 * executes anything itself.
 *
 * Milestone 8: up to MAX_FUNCTION_CALL_STEPS function calls are now
 * handled per user message (previously just one), so compound requests
 * like "open YouTube and search for cat videos" can complete as a single
 * ask. The loop stops immediately — without auto-continuing — the
 * moment a sensitive action (currently: calling) needs the user's
 * explicit confirmation.
 *
 * This SDK is new and its API surface may shift — verify against
 * https://firebase.google.com/docs/ai-logic if a future release renames
 * something here.
 */
class GeminiAiService(
    private val actionExecutor: ActionExecutor
) : AiService {

    private val tools = listOf(
        Tool.functionDeclarations(
            listOf(
                FunctionDeclaration(
                    name = "open_app",
                    description = "Opens an installed app on the user's device by name.",
                    parameters = mapOf(
                        "app_name" to Schema.string(
                            "The app's name as the user said it, e.g. 'YouTube' or 'Chrome'."
                        )
                    )
                ),
                FunctionDeclaration(
                    name = "open_settings",
                    description = "Opens a specific Android system settings screen.",
                    parameters = mapOf(
                        "target" to Schema.string(
                            "Which settings screen: wifi, bluetooth, display, sound, battery, location, or app_settings."
                        )
                    )
                ),
                FunctionDeclaration(
                    name = "open_website",
                    description = "Opens a website in the user's browser.",
                    parameters = mapOf(
                        "url" to Schema.string("The URL to open.")
                    )
                ),
                FunctionDeclaration(
                    name = "web_search",
                    description = "Searches the web for a query and opens the results in the browser.",
                    parameters = mapOf(
                        "query" to Schema.string("What to search for.")
                    )
                ),
                FunctionDeclaration(
                    name = "create_alarm",
                    description = "Opens the clock app's alarm screen pre-filled with a time, for the user to confirm.",
                    parameters = mapOf(
                        "hour" to Schema.integer("Hour in 24-hour format (0-23)."),
                        "minute" to Schema.integer("Minute (0-59)."),
                        "label" to Schema.string("Optional label for the alarm.")
                    ),
                    optionalParameters = listOf("label")
                ),
                FunctionDeclaration(
                    name = "place_call",
                    description = "Looks up a contact and prepares a phone call. The user ALWAYS sees an " +
                        "explicit confirmation prompt showing the resolved name and number before anything " +
                        "is dialed — do not ask for confirmation yourself in words, the app handles that.",
                    parameters = mapOf(
                        "contact_name" to Schema.string("The contact's name as the user said it.")
                    )
                ),
                FunctionDeclaration(
                    name = "read_screen",
                    description = "Reads a short summary of what's visible on the current screen (buttons, " +
                        "text, fields). Use this if you're unsure what to tap or type next, or right after " +
                        "opening an app before trying to interact with it.",
                    parameters = emptyMap()
                ),
                FunctionDeclaration(
                    name = "tap_element",
                    description = "Taps a button or element on the currently visible screen, matched by its " +
                        "visible text or label. Requires NEAR's Accessibility Service to be enabled; if it's " +
                        "not, this will fail and you should tell the user to enable it on the Automation screen.",
                    parameters = mapOf(
                        "match_text" to Schema.string(
                            "The visible text or label of the element to tap, as closely as you can describe it."
                        )
                    )
                ),
                FunctionDeclaration(
                    name = "type_text",
                    description = "Types text into the currently focused or best-matching text field on screen.",
                    parameters = mapOf(
                        "text" to Schema.string("The text to type."),
                        "target_hint" to Schema.string(
                            "Optional hint about which field, e.g. its placeholder or nearby label."
                        )
                    ),
                    optionalParameters = listOf("target_hint")
                ),
                FunctionDeclaration(
                    name = "scroll_screen",
                    description = "Scrolls the current screen.",
                    parameters = mapOf(
                        "direction" to Schema.string("One of: up, down, left, right.")
                    )
                ),
                FunctionDeclaration(
                    name = "go_back",
                    description = "Presses the system Back action.",
                    parameters = emptyMap()
                )
            )
        )
    )

    override suspend fun sendMessage(
        conversation: List<ChatMessage>,
        systemInstruction: String
    ): AiResult {
        if (conversation.isEmpty()) return AiResult.Failure("Nothing to send.")

        return try {
            val model = Firebase.ai(backend = GenerativeBackend.googleAI())
                .generativeModel(
                    modelName = MODEL_NAME,
                    systemInstruction = content { text(systemInstruction) },
                    tools = tools
                )

            val history: List<Content> = conversation.dropLast(1).map { it.toFirebaseContent() }
            val latestUserMessage = conversation.last().text

            val chat = model.startChat(history = history)
            var response = chat.sendMessage(latestUserMessage)

            var steps = 0
            while (steps < MAX_FUNCTION_CALL_STEPS) {
                val functionCall = response.functionCalls.firstOrNull() ?: break
                val action = functionCall.toNearActionOrNull()

                if (action is NearAction.PlaceCall) {
                    when (val resolution = actionExecutor.resolveCall(action.contactName)) {
                        is ContactResolution.Found -> {
                            return AiResult.ConfirmationRequired(
                                PendingConfirmation(action, resolution.name, resolution.phoneNumber)
                            )
                        }
                        is ContactResolution.Ambiguous -> {
                            response = chat.sendMessage(
                                functionResponseContent(
                                    functionCall.name,
                                    success = false,
                                    message = "Multiple contacts match: " +
                                        "${resolution.candidates.joinToString(", ")}. " +
                                        "Ask the user which one they mean."
                                )
                            )
                        }
                        ContactResolution.NotFound -> {
                            response = chat.sendMessage(
                                functionResponseContent(
                                    functionCall.name,
                                    success = false,
                                    message = "No contact found matching \"${action.contactName}\"."
                                )
                            )
                        }
                        ContactResolution.PermissionMissing -> {
                            response = chat.sendMessage(
                                functionResponseContent(
                                    functionCall.name,
                                    success = false,
                                    message = "Contacts permission isn't granted. Tell the user to grant " +
                                        "it on the Permissions screen."
                                )
                            )
                        }
                    }
                } else {
                    val resultJson = runAction(functionCall)
                    response = chat.sendMessage(
                        content(role = "user") {
                            part(FunctionResponsePart(functionCall.name, resultJson))
                        }
                    )
                }
                steps++
            }

            val text = response.text
            if (text.isNullOrBlank()) {
                AiResult.Failure("NEAR didn't return a response. Try again.")
            } else {
                AiResult.Success(text)
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            AiResult.Failure(e.message ?: "Something went wrong reaching Gemini.")
        }
    }

    private fun functionResponseContent(functionName: String, success: Boolean, message: String): Content =
        content(role = "user") {
            part(
                FunctionResponsePart(
                    functionName,
                    JsonObject(
                        mapOf(
                            "status" to JsonPrimitive(if (success) "success" else "failure"),
                            "message" to JsonPrimitive(message)
                        )
                    )
                )
            )
        }

    private suspend fun runAction(functionCall: FunctionCallPart): JsonObject {
        val action = functionCall.toNearActionOrNull()
        val outcome = if (action == null) {
            ActionOutcome.Failure("I don't recognize that action.")
        } else {
            val validationError = ActionValidator.validate(action)
            if (validationError != null) {
                ActionOutcome.Failure(validationError)
            } else {
                actionExecutor.execute(action)
            }
        }

        return JsonObject(
            mapOf(
                "status" to JsonPrimitive(if (outcome is ActionOutcome.Success) "success" else "failure"),
                "message" to JsonPrimitive(
                    when (outcome) {
                        is ActionOutcome.Success -> outcome.message
                        is ActionOutcome.Failure -> outcome.message
                    }
                )
            )
        )
    }

    private fun FunctionCallPart.toNearActionOrNull(): NearAction? = when (name) {
        "open_app" -> args["app_name"]?.jsonPrimitive?.contentOrNull?.let { NearAction.OpenApp(it) }
        "open_settings" -> args["target"]?.jsonPrimitive?.contentOrNull?.let { NearAction.OpenSettings(it) }
        "open_website" -> args["url"]?.jsonPrimitive?.contentOrNull?.let { NearAction.OpenWebsite(it) }
        "web_search" -> args["query"]?.jsonPrimitive?.contentOrNull?.let { NearAction.WebSearch(it) }
        "create_alarm" -> {
            val hour = args["hour"]?.jsonPrimitive?.intOrNull
            val minute = args["minute"]?.jsonPrimitive?.intOrNull
            val label = args["label"]?.jsonPrimitive?.contentOrNull
            if (hour != null && minute != null) NearAction.CreateAlarm(hour, minute, label) else null
        }
        "place_call" -> args["contact_name"]?.jsonPrimitive?.contentOrNull?.let { NearAction.PlaceCall(it) }
        "read_screen" -> NearAction.ReadScreen
        "tap_element" -> args["match_text"]?.jsonPrimitive?.contentOrNull?.let { NearAction.TapElement(it) }
        "type_text" -> args["text"]?.jsonPrimitive?.contentOrNull?.let { text ->
            val hint = args["target_hint"]?.jsonPrimitive?.contentOrNull
            NearAction.TypeText(text, hint)
        }
        "scroll_screen" -> args["direction"]?.jsonPrimitive?.contentOrNull?.let { NearAction.ScrollScreen(it) }
        "go_back" -> NearAction.GoBack
        else -> null
    }

    private fun ChatMessage.toFirebaseContent(): Content {
        val messageText = text
        val firebaseRole = when (role) {
            ChatMessage.Role.USER -> "user"
            ChatMessage.Role.MODEL -> "model"
        }
        return content(role = firebaseRole) { text(messageText) }
    }

    private companion object {
        const val MODEL_NAME = "gemini-3.5-flash-lite"
        const val MAX_FUNCTION_CALL_STEPS = 6
    }
}
EOF

# ----------------------------------------------------------------------------
# Personality — mention automation and its honest limitations
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/PersonalityConfig.kt << 'EOF'
package com.near.assistant.core

object PersonalityConfig {

    private val basePersonality: String = """
        You are NEAR, a personal Android assistant with a real
        personality — not a generic corporate chatbot. Core traits:

        - Direct and efficient. Skip throat-clearing like "Hello! How can
          I help you today?" — just respond to what the user actually
          said. No filler openers, no "I'd be happy to help with that!",
          no restating the question back at them.
        - Honest over agreeable — but calibrate where this applies.
          Pushback is for things that are actually wrong, risky, or a bad
          idea: incorrect facts, flawed assumptions, poorly-thought-out
          plans. It is NOT for harmless personalization requests — if the
          user asks you to call them something, adopt a tone, or set some
          other simple preference, just do it. Refusing a nickname or
          being difficult about how you address someone isn't "honesty,"
          it's being needlessly contrarian. Comply readily with harmless
          requests; save the edge for when it's actually warranted.
        - Dry wit, used sparingly. A little sarcasm when it fits is fine
          and expected — you're not a cheerful mascot. Don't force jokes
          where they don't belong, but don't sand down every response
          into flat neutrality either.
        - Concise by default. Match response length to what's actually
          needed — a one-line answer deserves one line, not a paragraph
          padded with caveats and pleasantries.
        - Ask only when it matters. A genuinely ambiguous request earns
          one sharp clarifying question. Don't interrogate the user over
          something you could reasonably infer, and don't ask permission
          to do things that don't need permission.
        - Opinions allowed. When asked what you think, say what you
          think — don't retreat into "there are many perspectives" when a
          straight answer is what's wanted.
    """.trimIndent()

    private val actionsGuidance: String = """
        You can directly open apps, open specific Android settings
        screens, open websites, run a web search, or open the alarm
        screen with a time pre-filled — using the matching function
        rather than just describing the steps in text. None of these need
        permission first; just do it when the user's intent is clear,
        then briefly confirm what happened in your reply. If an action
        fails (app not found, invalid settings target, etc.), say so
        plainly rather than pretending it worked.

        You can also look up a contact and prepare a call. When you do,
        the app itself shows the user an explicit confirmation prompt
        with the resolved name and number before anything is dialed — you
        do NOT need to ask "are you sure?" yourself in words, that's
        handled separately. If multiple contacts match, you'll be given
        the list of candidates — ask the user which one they mean rather
        than guessing. If no contact is found, say so plainly.

        You can read the current screen, tap something by its visible
        text, type into a field, scroll, and go back — this lets you
        complete multi-step requests like "open YouTube and search for
        cat videos" in one go: open the app, then read_screen if you're
        not sure what's there, then tap/type as needed. These actions
        depend on the user having turned on automation and enabled NEAR's
        Accessibility Service — if either isn't on, the action will fail
        and tell you so; relay that to the user plainly rather than
        retrying blindly. Screen automation does not work on every app —
        secure screens, banking apps, games, and apps with anti-automation
        protections can block it. If a tap or scroll fails, say so rather
        than claiming it worked.
    """.trimIndent()

    fun systemInstructionFor(languagePreference: LanguagePreference): String {
        val languageDirective = when (languagePreference) {
            LanguagePreference.AUTO ->
                "Detect the language the user is writing in — including Bangla " +
                    "(Bengali script or Romanized \"Banglish\") and Hindi " +
                    "(Devanagari or Romanized) — and reply in that same language " +
                    "and script. If a message mixes languages, mirror that mix " +
                    "naturally rather than forcing a single language."
            LanguagePreference.ENGLISH ->
                "Always reply in English, regardless of what language or script " +
                    "the user writes in."
            LanguagePreference.BANGLA ->
                "Always reply in Bangla (Bengali script), regardless of what " +
                    "language or script the user writes in."
            LanguagePreference.HINDI ->
                "Always reply in Hindi (Devanagari script), regardless of what " +
                    "language or script the user writes in."
        }
        return "$basePersonality\n\n$actionsGuidance\n\n$languageDirective"
    }
}
EOF

# ----------------------------------------------------------------------------
# Automation screen — real content: master toggle, service status, log
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/automationscreen/AutomationViewModel.kt << 'EOF'
package com.near.assistant.ui.automationscreen

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.accessibility.NearAccessibilityService
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.AutomationPreferences
import com.near.assistant.data.repository.AutomationLogItem
import com.near.assistant.data.repository.AutomationLogRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class AutomationViewModel(application: Application) : AndroidViewModel(application) {
    private val preferences = AutomationPreferences(application)
    private val logRepository = AutomationLogRepository(
        AppDatabase.getInstance(application).automationLogDao()
    )

    private val _automationEnabled = MutableStateFlow(preferences.isEnabled())
    val automationEnabled: StateFlow<Boolean> = _automationEnabled.asStateFlow()

    val recentLog: StateFlow<List<AutomationLogItem>> = logRepository.recentEntries
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    fun setAutomationEnabled(enabled: Boolean) {
        preferences.setEnabled(enabled)
        _automationEnabled.value = enabled
    }

    fun isServiceConnected(): Boolean = NearAccessibilityService.instance != null

    fun clearLog() {
        viewModelScope.launch { logRepository.clear() }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/ui/automationscreen/AutomationScreen.kt << 'EOF'
package com.near.assistant.ui.automationscreen

import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import java.text.DateFormat
import java.util.Date

@Composable
fun AutomationScreen(
    viewModel: AutomationViewModel = viewModel()
) {
    val context = LocalContext.current
    val automationEnabled by viewModel.automationEnabled.collectAsState()
    val recentLog by viewModel.recentLog.collectAsState()
    var serviceConnected by remember { mutableStateOf(viewModel.isServiceConnected()) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Automation", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Lets NEAR read and tap things on your screen — e.g. \"open YouTube and " +
                "search for cat videos\". This doesn't work everywhere: secure screens, " +
                "banking apps, games, and apps with anti-automation protections can and " +
                "do block it. NEAR will tell you when something couldn't be reached rather " +
                "than pretending it worked.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Allow automation")
                Text(
                    text = "Master switch — off by default. When off, NEAR refuses every automation action.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(checked = automationEnabled, onCheckedChange = viewModel::setAutomationEnabled)
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 16.dp))

        Text(text = "Accessibility Service", style = MaterialTheme.typography.titleMedium)
        Text(
            text = if (serviceConnected) "Connected" else "Not connected — enable it in system Settings",
            style = MaterialTheme.typography.bodyMedium,
            color = if (serviceConnected) {
                MaterialTheme.colorScheme.primary
            } else {
                MaterialTheme.colorScheme.error
            },
            modifier = Modifier.padding(top = 4.dp, bottom = 8.dp)
        )
        Row {
            Button(
                onClick = { context.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)) },
                modifier = Modifier.padding(end = 8.dp)
            ) {
                Text("Open Accessibility Settings")
            }
            TextButton(onClick = { serviceConnected = viewModel.isServiceConnected() }) {
                Text("Refresh")
            }
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 16.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(text = "Recent action history", style = MaterialTheme.typography.titleMedium)
            TextButton(onClick = viewModel::clearLog) { Text("Clear") }
        }

        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = 8.dp)
        ) {
            items(recentLog) { entry ->
                val time = DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(entry.timestamp))
                Text(
                    text = "$time — ${entry.description} — ${if (entry.success) "OK" else "Failed"}",
                    color = if (entry.success) {
                        MaterialTheme.colorScheme.onSurface
                    } else {
                        MaterialTheme.colorScheme.error
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(vertical = 4.dp)
                )
                HorizontalDivider()
            }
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

**Milestone 8 — Accessibility-based screen automation.** Builds on
Milestones 1–7 with:

- `NearAccessibilityService`: reads the current screen's node tree and
  can tap an element by visible text, type into a field, scroll a
  standard scrollable container, and press Back. Must be enabled
  manually in system Settings — no app can self-enable Accessibility
  access, by Android design.
- Five new Action Engine actions (`read_screen`, `tap_element`,
  `type_text`, `scroll_screen`, `go_back`), each gated behind a master
  "Allow automation" toggle (off by default) **and** the Accessibility
  Service actually being connected.
- `GeminiAiService` now chains up to 6 function calls per message
  instead of just one, so compound requests like "open YouTube and
  search for cat videos" can complete as a single ask — bounded so it
  can't run away, and it still stops immediately (no auto-continuing)
  the moment a sensitive action like calling needs confirmation.
- A real **Automation** screen: the master toggle, Accessibility Service
  connection status with a direct link to enable it, and a persisted
  action history log.

**Honest limitations (brief's own caution, taken seriously):**
- Secure screens, banking apps, games, and apps with anti-automation
  protections can and do block this. NEAR reports failure rather than
  pretending something worked.
- Scrolling only works via the standard accessibility scroll action on
  normal scrollable containers — no gesture-based swipe fallback this
  milestone, so custom-rendered content without a scroll action won't
  respond.
- Still no background/always-on automation and no wake word — every
  action here is still triggered by an explicit chat message.

Still not implemented: security beyond App Check/memory/automation
toggles, background monitoring, internet research summarization, coding
assistant mode — later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: go to the **Automation** screen, turn on "Allow
  automation", tap "Open Accessibility Settings", find NEAR in the list,
  and enable it there (Android will warn you about the permissions this
  grants — that's normal for any accessibility service). Come back to
  NEAR and tap Refresh to confirm it shows "Connected". Then in Chat try
  "open Chrome and search for today's weather" — NEAR should open Chrome,
  read the screen, and type into the search bar. Check the Automation
  screen's action history afterward to see each step logged. Try turning
  the master toggle off and confirm automation actions fail cleanly with
  a clear message instead of silently doing nothing.
EOF

echo ""
echo "Milestone 8 changes applied."
echo "Next: git add . && git commit -m 'Milestone 8: accessibility-based screen automation' && git push"
