package com.streak.app

import android.content.Context
import android.net.Uri
import java.nio.charset.StandardCharsets
import java.time.LocalDate
import org.json.JSONArray
import org.json.JSONObject

object TodosPayload {

    private const val PREFS = "HomeWidgetPreferences"
    private const val KEY = "todos_data"
    private val CHECKLIST_REGEX = Regex("^(\\s*[-*+]\\s+\\[)([ xX])(\\])(?:\\s+(.*))?$")
    private val FENCE_REGEX = Regex("^\\s*(`{3,}|~{3,})")

    fun todayEpochDay(): Long = LocalDate.now().toEpochDay()

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun raw(context: Context): JSONObject? = try {
        val json = prefs(context).getString(KEY, null)
        if (json.isNullOrEmpty()) null else JSONObject(json)
    } catch (e: Exception) {
        null
    }

    fun isMarkdownMode(context: Context): Boolean =
        raw(context)?.optString("mode") == "markdown"

    fun markdownUri(context: Context): String =
        raw(context)?.optString("mdUri").orEmpty()

    fun fileName(context: Context): String =
        raw(context)?.optString("fileName").orEmpty()

    fun urgentSummary(context: Context): String =
        raw(context)?.optString("urgentSummary").orEmpty()

    fun due(context: Context, all: Boolean): List<JSONObject> {
        val root = raw(context) ?: return emptyList()
        val todos = root.optJSONArray("todos") ?: return emptyList()
        val isMd = root.optString("mode") == "markdown"
        val today = todayEpochDay()
        val out = mutableListOf<JSONObject>()
        for (i in 0 until todos.length()) {
            val todo = todos.optJSONObject(i) ?: continue
            val day = todo.optLong("day", -1L)
            val done = todo.optBoolean("done", false)
            if (isMd || all || done || day < 0L || day <= today) out.add(todo)
        }
        return out
    }

    fun findById(context: Context, id: String): JSONObject? {
        val todos = raw(context)?.optJSONArray("todos") ?: return null
        for (i in 0 until todos.length()) {
            val todo = todos.optJSONObject(i) ?: continue
            if (todo.optString("id") == id) return todo
        }
        return null
    }

    fun toggleDone(context: Context, id: String): Boolean {
        synchronized(this) {
            val root = raw(context) ?: return false
            val todos = root.optJSONArray("todos") ?: return false
            val kept = JSONArray()
            var flipped = false
            for (i in 0 until todos.length()) {
                val todo = todos.optJSONObject(i) ?: continue
                if (!flipped && todo.optString("id") == id) {
                    flipped = true
                    todo.put("done", !todo.optBoolean("done", false))
                }
                kept.put(todo)
            }
            if (!flipped) return false
            root.put("todos", kept)
            prefs(context).edit().putString(KEY, root.toString()).commit()
            return true
        }
    }

    /**
     * Scheme 2: directly toggles the matching Markdown task line in the bound SAF document,
     * preserving non-todo lines, code fences, and original CRLF/LF line endings.
     */
    fun toggleMarkdownSaf(
        context: Context,
        uriStr: String,
        lineIndex: Int,
        expectedTitle: String,
        expectedDone: Boolean? = null,
    ): Boolean {
        if (uriStr.isEmpty()) return false
        return try {
            val uri = Uri.parse(uriStr)
            val resolver = context.contentResolver
            val content = resolver.openInputStream(uri)?.use {
                it.readBytes().toString(StandardCharsets.UTF_8)
            } ?: return false

            val updated = toggleMarkdownContent(content, lineIndex, expectedTitle, expectedDone)
                ?: return false

            val bytes = updated.toByteArray(StandardCharsets.UTF_8)
            val out = try {
                resolver.openOutputStream(uri, "rwt")
            } catch (_: Exception) {
                null
            } ?: try {
                resolver.openOutputStream(uri, "wt")
            } catch (_: Exception) {
                null
            } ?: resolver.openOutputStream(uri, "w") ?: return false

            out.use {
                it.write(bytes)
                it.flush()
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    internal fun toggleMarkdownContent(
        content: String,
        preferredLineIndex: Int,
        expectedTitle: String,
        expectedDone: Boolean? = null,
    ): String? {
        val lines = mutableListOf<String>()
        val endings = mutableListOf<String>()
        var start = 0
        var i = 0
        while (i < content.length) {
            val ch = content[i]
            if (ch == '\r' && i + 1 < content.length && content[i + 1] == '\n') {
                lines.add(content.substring(start, i))
                endings.add("\r\n")
                i += 2
                start = i
            } else if (ch == '\n' || ch == '\r') {
                lines.add(content.substring(start, i))
                endings.add(ch.toString())
                i += 1
                start = i
            } else {
                i += 1
            }
        }
        if (start <= content.length) {
            lines.add(content.substring(start))
            endings.add("")
        }

        // Mark lines inside fenced code blocks so we never mutate code snippets
        val inFence = BooleanArray(lines.size)
        var fenceChar: Char? = null
        var fenceLen = 0
        for (idx in lines.indices) {
            val match = FENCE_REGEX.find(lines[idx])
            if (match != null) {
                val token = match.groupValues[1]
                val c = token[0]
                if (fenceChar == null) {
                    fenceChar = c
                    fenceLen = token.length
                    inFence[idx] = true
                    continue
                } else if (fenceChar == c && token.length >= fenceLen) {
                    inFence[idx] = true
                    fenceChar = null
                    fenceLen = 0
                    continue
                }
            }
            inFence[idx] = fenceChar != null
        }

        val targetTrimmed = expectedTitle.trim()
        var targetIdx = -1
        if (preferredLineIndex in lines.indices && !inFence[preferredLineIndex]) {
            val m = CHECKLIST_REGEX.matchEntire(lines[preferredLineIndex])
            if (m != null && m.groupValues[4].trim() == targetTrimmed) {
                targetIdx = preferredLineIndex
            }
        }
        if (targetIdx < 0 && targetTrimmed.isNotEmpty()) {
            var firstTitleMatch = -1
            for (idx in lines.indices) {
                if (inFence[idx]) continue
                val m = CHECKLIST_REGEX.matchEntire(lines[idx]) ?: continue
                if (m.groupValues[4].trim() != targetTrimmed) continue
                if (firstTitleMatch < 0) firstTitleMatch = idx
                val lineDone = m.groupValues[2].equals("x", ignoreCase = true)
                if (expectedDone == null || lineDone == expectedDone) {
                    targetIdx = idx
                    break
                }
            }
            if (targetIdx < 0) targetIdx = firstTitleMatch
        }
        if (targetIdx < 0) return null

        val match = CHECKLIST_REGEX.matchEntire(lines[targetIdx]) ?: return null
        val isDone = match.groupValues[2].equals("x", ignoreCase = true)
        val nextMark = if (isDone) " " else "x"
        val tail = match.groupValues[4]
        val sep = if (tail.isEmpty()) "" else " "
        lines[targetIdx] = "${match.groupValues[1]}$nextMark${match.groupValues[3]}$sep$tail"

        val sb = StringBuilder(content.length)
        for (idx in lines.indices) {
            sb.append(lines[idx])
            sb.append(endings[idx])
        }
        return sb.toString()
    }
}
