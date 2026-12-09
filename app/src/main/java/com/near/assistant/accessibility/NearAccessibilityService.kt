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
