package com.streak.app

import android.content.Context
import android.content.res.Configuration
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.unit.ColorProvider
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

private val BRAND_PURPLE = Color(0xFF7C5CFC)
private val CALORIE_AMBER = Color(0xFFF59E0B)
private val URGENT_RED = Color(0xFFEF4444)
private val SAFE_GREEN = Color(0xFF22C55E)

class DailyOverviewWidget : GlanceAppWidget() {

    override val sizeMode = SizeMode.Exact

    private fun readPayload(context: Context): JSONObject? = try {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("daily_overview_data", null)
        if (raw.isNullOrEmpty()) null else JSONObject(raw)
    } catch (_: Exception) {
        null
    }

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            currentState(GlanceWidgets.REVISION)
            Content(context, readPayload(context))
        }
    }

    @Composable
    private fun Content(context: Context, data: JSONObject?) {
        val night = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val style = WidgetStyle.from(if (night) 0x16161C else 0xF7F7FA, 100, false, 1)
        val cardBg = if (night) Color(0xFF21212A) else Color(0xFFFFFFFF)
        val density = WidgetDraw.density(context)
        val size = LocalSize.current
        val wide = size.width.value >= 230f

        val weightKg = data?.takeIf { !it.isNull("weightKg") }?.optDouble("weightKg", Double.NaN)
            ?.takeIf { !it.isNaN() }
        val weightDelta = data?.takeIf { !it.isNull("weightDelta") }?.optDouble("weightDelta", Double.NaN)
            ?.takeIf { !it.isNaN() }
        val todayCal = data?.optInt("todayCalories", 0) ?: 0
        val calGoal = data?.optInt("calorieGoal", 0) ?: 0
        val mealCount = data?.optInt("mealCount", 0) ?: 0
        val dateLabel = data?.optString("dateLabel").orEmpty().ifEmpty { "今日概览" }
        val urgent = data?.optJSONArray("urgentItems") ?: JSONArray()

        WidgetSurface(style, radius = 22.dp) {
            if (wide) {
                Row(
                    modifier = GlanceModifier.fillMaxSize().padding(12.dp),
                ) {
                    val leftW = (size.width.value - 34f) * 0.48f
                    val rightW = (size.width.value - 34f) * 0.52f

                    Column(
                        modifier = GlanceModifier
                            .width(leftW.dp)
                            .fillMaxHeight()
                            .cornerRadius(16.dp)
                            .background(ColorProvider(cardBg))
                            .padding(11.dp)
                            .clickable(openPageAction(context, "stats")),
                    ) {
                        Drawn(
                            WidgetDraw.text(context, "身体 · $dateLabel", 11f, style.muted, 700, leftW - 22f),
                            density,
                        )
                        Spacer(GlanceModifier.height(6.dp))
                        val wText = weightKg?.let { String.format(Locale.US, "%.1f kg", it) } ?: "未记录体重"
                        Drawn(
                            WidgetDraw.text(context, wText, 19f, style.content, 800, leftW - 22f),
                            density,
                        )
                        if (weightDelta != null) {
                            val sign = if (weightDelta >= 0) "+" else ""
                            val dText = String.format(Locale.US, "较上次 %s%.1f kg", sign, weightDelta)
                            val dColor = if (weightDelta <= 0) SAFE_GREEN else CALORIE_AMBER
                            Drawn(
                                WidgetDraw.text(context, dText, 10.5f, dColor, 700, leftW - 22f),
                                density,
                            )
                        }
                        Spacer(GlanceModifier.defaultWeight())
                        val calLine = if (calGoal > 0) "$todayCal / $calGoal kcal" else "$todayCal kcal · ${mealCount}餐"
                        Drawn(
                            WidgetDraw.text(context, calLine, 11.5f, CALORIE_AMBER, 750, leftW - 22f),
                            density,
                        )
                        Spacer(GlanceModifier.height(4.dp))
                        ProgressBar(
                            ratio = if (calGoal > 0) (todayCal.toFloat() / calGoal).coerceIn(0f, 1f)
                            else if (mealCount > 0) (mealCount / 3f).coerceIn(0f, 1f) else 0f,
                            track = style.cell,
                            fill = if (calGoal > 0 && todayCal > calGoal) URGENT_RED else CALORIE_AMBER,
                            widthDp = (leftW - 22f).coerceAtLeast(40f),
                        )
                    }

                    Spacer(GlanceModifier.width(10.dp))

                    Column(
                        modifier = GlanceModifier
                            .defaultWeight()
                            .fillMaxHeight()
                            .cornerRadius(16.dp)
                            .background(ColorProvider(cardBg))
                            .padding(11.dp)
                            .clickable(openPageAction(context, "todos")),
                    ) {
                        Drawn(
                            WidgetDraw.text(context, "临期提醒", 11f, style.muted, 700, rightW - 22f),
                            density,
                        )
                        Spacer(GlanceModifier.height(6.dp))
                        if (urgent.length() == 0) {
                            Spacer(GlanceModifier.defaultWeight())
                            Drawn(
                                WidgetDraw.text(context, "暂无临期物品", 12.5f, SAFE_GREEN, 700, rightW - 22f),
                                density,
                            )
                            Drawn(
                                WidgetDraw.text(context, "物品与周期均状态良好", 10.5f, style.muted, 500, rightW - 22f),
                                density,
                            )
                            Spacer(GlanceModifier.defaultWeight())
                        } else {
                            val maxRows = urgent.length().coerceAtMost(3)
                            for (i in 0 until maxRows) {
                                val item = urgent.optJSONObject(i) ?: continue
                                UrgentItemLine(context, style, density, item, rightW - 22f)
                                if (i < maxRows - 1) Spacer(GlanceModifier.height(6.dp))
                            }
                        }
                    }
                }
            } else {
                val innerW = (size.width.value - 24f).coerceAtLeast(90f)
                Column(
                    modifier = GlanceModifier
                        .fillMaxSize()
                        .padding(12.dp)
                        .clickable(openPageAction(context, "stats")),
                ) {
                    Drawn(
                        WidgetDraw.text(context, "每日概览 · $dateLabel", 11f, style.muted, 700, innerW),
                        density,
                    )
                    Spacer(GlanceModifier.height(6.dp))
                    val wText = weightKg?.let { String.format(Locale.US, "%.1f kg", it) } ?: "-- kg"
                    Drawn(WidgetDraw.text(context, wText, 20f, style.content, 800, innerW), density)
                    Spacer(GlanceModifier.height(4.dp))
                    val calLine = if (calGoal > 0) "今日 $todayCal/$calGoal kcal" else "今日 $todayCal kcal"
                    Drawn(WidgetDraw.text(context, calLine, 11.5f, CALORIE_AMBER, 700, innerW), density)
                    Spacer(GlanceModifier.height(4.dp))
                    ProgressBar(
                        ratio = if (calGoal > 0) (todayCal.toFloat() / calGoal).coerceIn(0f, 1f)
                        else if (mealCount > 0) (mealCount / 3f).coerceIn(0f, 1f) else 0f,
                        track = style.cell,
                        fill = if (calGoal > 0 && todayCal > calGoal) URGENT_RED else BRAND_PURPLE,
                        widthDp = innerW,
                    )
                    Spacer(GlanceModifier.defaultWeight())
                    val first = if (urgent.length() > 0) urgent.optJSONObject(0) else null
                    if (first != null) {
                        val name = first.optString("name")
                        val label = first.optString("label")
                        val color = if (first.optString("urgency") == "expired") URGENT_RED else CALORIE_AMBER
                        Drawn(
                            WidgetDraw.text(context, "$name · $label", 11f, color, 700, innerW),
                            density,
                        )
                    } else {
                        Drawn(
                            WidgetDraw.text(context, "暂无临期物品", 11f, SAFE_GREEN, 650, innerW),
                            density,
                        )
                    }
                }
            }
        }
    }

    @Composable
    private fun ProgressBar(ratio: Float, track: Color, fill: Color, widthDp: Float) {
        val fillW = (widthDp * ratio).coerceAtLeast(if (ratio > 0f) 6f else 0f)
        Box(
            modifier = GlanceModifier
                .fillMaxWidth()
                .height(6.dp)
                .cornerRadius(3.dp)
                .background(ColorProvider(track)),
        ) {
            if (fillW > 0f) {
                Box(
                    modifier = GlanceModifier
                        .width(fillW.dp)
                        .height(6.dp)
                        .cornerRadius(3.dp)
                        .background(ColorProvider(fill)),
                ) {}
            }
        }
    }

    @Composable
    private fun UrgentItemLine(
        context: Context,
        style: WidgetStyle,
        density: Float,
        item: JSONObject,
        width: Float,
    ) {
        val name = item.optString("name")
        val label = item.optString("label")
        val expired = item.optString("urgency") == "expired"
        val accent = if (expired) URGENT_RED else CALORIE_AMBER
        Row(
            modifier = GlanceModifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = GlanceModifier
                    .width(3.dp)
                    .height(22.dp)
                    .cornerRadius(2.dp)
                    .background(ColorProvider(accent)),
            ) {}
            Spacer(GlanceModifier.width(7.dp))
            Column(modifier = GlanceModifier.defaultWeight()) {
                Drawn(WidgetDraw.text(context, name, 12f, style.content, 700, width - 14f), density)
                Drawn(WidgetDraw.text(context, label, 10f, accent, 650, width - 14f), density)
            }
        }
    }
}
