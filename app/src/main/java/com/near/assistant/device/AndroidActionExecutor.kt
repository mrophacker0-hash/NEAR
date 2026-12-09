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
