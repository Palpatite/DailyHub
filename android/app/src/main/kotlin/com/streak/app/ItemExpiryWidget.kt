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
import androidx.glance.appwidget.lazy.LazyColumn
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.unit.ColorProvider
import org.json.JSONArray
import org.json.JSONObject

private val EXPIRY_RED = Color(0xFFEF4444)
private val EXPIRY_AMBER = Color(0xFFF59E0B)
private val EXPIRY_GREEN = Color(0xFF22C55E)

class ItemExpiryWidget : GlanceAppWidget() {

    override val sizeMode = SizeMode.Exact

    private fun readPayload(context: Context): JSONObject? = try {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("item_expiry_data", null)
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
        val width = (LocalSize.current.width.value - 24f).coerceAtLeast(110f)

        val expired = data?.optInt("expiredCount", 0) ?: 0
        val warning = data?.optInt("warningCount", 0) ?: 0
        val items = data?.optJSONArray("items") ?: JSONArray()

        val badgeText = when {
            expired > 0 && warning > 0 -> "$expired 过期 · $warning 临期"
            expired > 0 -> "$expired 项已过期"
            warning > 0 -> "$warning 项临期"
            items.length() > 0 -> "全部正常"
            else -> "暂无记录"
        }
        val badgeColor = when {
            expired > 0 -> EXPIRY_RED
            warning > 0 -> EXPIRY_AMBER
            else -> EXPIRY_GREEN
        }

        WidgetSurface(style, radius = 22.dp) {
            Column(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .padding(12.dp)
                    .clickable(openPageAction(context, "todos")),
            ) {
                Row(
                    modifier = GlanceModifier.fillMaxWidth().padding(bottom = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(modifier = GlanceModifier.defaultWeight()) {
                        Drawn(
                            WidgetDraw.text(context, "物品临期与保修", 13.5f, style.content, 800, width * 0.56f),
                            density,
                        )
                    }
                    Drawn(
                        WidgetDraw.text(context, badgeText, 11f, badgeColor, 700, width * 0.42f),
                        density,
                    )
                }

                Column(
                    modifier = GlanceModifier
                        .fillMaxWidth()
                        .defaultWeight()
                        .cornerRadius(16.dp)
                        .background(ColorProvider(cardBg))
                        .padding(horizontal = 11.dp, vertical = 8.dp),
                ) {
                    if (items.length() == 0) {
                        Box(
                            modifier = GlanceModifier.fillMaxSize(),
                            contentAlignment = Alignment.Center,
                        ) {
                            Drawn(
                                WidgetDraw.text(context, "打开 DailyHub 添加药品或电子产品", 12f, style.muted, 600, width - 26f),
                                density,
                            )
                        }
                    } else {
                        val rowRoom = (width - 26f).coerceAtLeast(90f)
                        LazyColumn(modifier = GlanceModifier.fillMaxSize()) {
                            items(items.length()) { idx ->
                                val obj = items.optJSONObject(idx)
                                if (obj != null) {
                                    ItemRow(context, style, density, obj, rowRoom)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @Composable
    private fun ItemRow(
        context: Context,
        style: WidgetStyle,
        density: Float,
        obj: JSONObject,
        width: Float,
    ) {
        val name = obj.optString("name")
        val cat = when (obj.optString("category")) {
            "medicine" -> "药品"
            "electronics" -> "电子"
            "consumable" -> "耗材"
            "subscription" -> "订阅"
            "document" -> "证件"
            else -> "物品"
        }
        val label = obj.optString("label")
        val urgency = obj.optString("urgency")
        val accent = when (urgency) {
            "expired" -> EXPIRY_RED
            "warning" -> EXPIRY_AMBER
            else -> EXPIRY_GREEN
        }

        Row(
            modifier = GlanceModifier
                .fillMaxWidth()
                .padding(vertical = 4.dp)
                .clickable(openPageAction(context, "todos")),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = GlanceModifier
                    .width(3.dp)
                    .height(24.dp)
                    .cornerRadius(2.dp)
                    .background(ColorProvider(accent)),
            ) {}
            Spacer(GlanceModifier.width(8.dp))
            Column(modifier = GlanceModifier.defaultWeight()) {
                Drawn(
                    WidgetDraw.text(context, name, 12.5f, style.content, 700, width * 0.56f),
                    density,
                )
                Drawn(
                    WidgetDraw.text(context, cat, 10f, style.muted, 600, width * 0.4f),
                    density,
                )
            }
            Spacer(GlanceModifier.width(6.dp))
            Drawn(
                WidgetDraw.text(context, label, 11f, accent, 750, width * 0.36f),
                density,
            )
        }
    }
}
