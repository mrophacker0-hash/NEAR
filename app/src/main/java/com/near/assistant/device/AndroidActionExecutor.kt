package com.near.assistant.device

import android.content.Context
import com.near.assistant.domain.action.ActionExecutor
import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.NearAction

class AndroidActionExecutor(context: Context) : ActionExecutor {
    private val appLauncher = AppLauncher(context)
    private val settingsLauncher = SettingsLauncher(context)
    private val webLauncher = WebLauncher(context)
    private val alarmLauncher = AlarmLauncher(context)

    override fun execute(action: NearAction): ActionOutcome = when (action) {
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
    }
}
