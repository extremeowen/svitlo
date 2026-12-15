package ua.volyn.svitlo.schedule

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class ScheduleWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            updateWidget(
                context,
                appWidgetManager,
                widgetId,
                widgetData,
                appWidgetManager.getAppWidgetOptions(widgetId),
            )
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateWidget(
            context,
            appWidgetManager,
            appWidgetId,
            es.antonborri.home_widget.HomeWidgetPlugin.getData(context),
            newOptions,
        )
    }

    private fun updateWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        widgetData: SharedPreferences,
        options: android.os.Bundle,
    ) {
        val openAppIntent = Intent(context, MainActivity::class.java)
        val openAppPendingIntent = PendingIntent.getActivity(
            context,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
        val isCompact = minWidth < 220 || minHeight < 120
        val layout = if (isCompact) {
            R.layout.svitlo_schedule_widget_compact
        } else {
            R.layout.svitlo_schedule_widget
        }
        val views = RemoteViews(context.packageName, layout).apply {
            val isLightBackground =
                widgetData.getString("widgetBackground", "dark") == "light"
            val accentColor = when (widgetData.getString("widgetAccent", "orange")) {
                "blue" -> Color.rgb(80, 145, 255)
                "green" -> Color.rgb(52, 199, 89)
                "purple" -> Color.rgb(175, 115, 255)
                else -> Color.rgb(255, 166, 64)
            }
            val primaryTextColor = if (isLightBackground) {
                Color.rgb(28, 28, 30)
            } else {
                Color.WHITE
            }
            val secondaryTextColor = if (isLightBackground) {
                Color.rgb(70, 70, 75)
            } else {
                Color.rgb(229, 231, 235)
            }
            setInt(
                R.id.widget_root,
                "setBackgroundResource",
                if (isLightBackground) {
                    R.drawable.svitlo_widget_background_light
                } else {
                    R.drawable.svitlo_widget_background
                },
            )
            val status = widgetData.getString(
                "status",
                "Відкрийте застосунок, щоб вибрати свою чергу.",
            ).orEmpty()
            val languageCode = widgetData.getString("languageCode", "uk")
            val isOutage = status.contains("відключення", ignoreCase = true) ||
                status.contains("outage", ignoreCase = true)
            val isAvailable = status.contains("світло є", ignoreCase = true) ||
                status.contains("power is scheduled to be available", ignoreCase = true)
            val statusColor = when {
                isOutage -> Color.rgb(255, 157, 48)
                isAvailable -> Color.rgb(52, 199, 89)
                else -> secondaryTextColor
            }
            setInt(
                R.id.widget_status_container,
                "setBackgroundResource",
                if (isLightBackground) {
                    R.drawable.svitlo_widget_status_light
                } else {
                    R.drawable.svitlo_widget_status_dark
                },
            )
            setTextViewText(
                R.id.widget_queue,
                widgetData.getString("queue", "Чергу не обрано"),
            )
            setTextViewText(
                R.id.widget_status,
                if (isCompact) compactStatus(status) else status,
            )
            setTextColor(R.id.widget_queue, if (isCompact) accentColor else primaryTextColor)
            setTextColor(R.id.widget_status, statusColor)
            if (!isCompact) {
                val showNextChange = widgetData.getBoolean("showNextChange", true)
                val showSource = widgetData.getBoolean("showSource", true)
                setTextViewText(
                    R.id.widget_next_change,
                    widgetData.getString("nextChange", ""),
                )
                setViewVisibility(
                    R.id.widget_next_change,
                    if (showNextChange) View.VISIBLE else View.GONE,
                )
                val source = widgetData.getString("source", "").orEmpty()
                val updatedAt = widgetData.getString("updatedAt", "").orEmpty()
                setTextViewText(
                    R.id.widget_source,
                    if (source.isNotEmpty() || updatedAt.isNotEmpty()) {
                        listOf(source, updatedAt.takeIf { it.isNotEmpty() })
                            .filterNotNull()
                            .joinToString(" · ")
                    } else if (languageCode == "en") {
                        "Updated while the app is open"
                    } else {
                        "Оновлюється з відкритого застосунку"
                    },
                )
                setViewVisibility(
                    R.id.widget_source,
                    if (showSource) View.VISIBLE else View.GONE,
                )
                setTextColor(R.id.widget_brand, accentColor)
                setTextColor(R.id.widget_queue, primaryTextColor)
                setTextColor(R.id.widget_status, statusColor)
                setTextColor(R.id.widget_next_change, secondaryTextColor)
                setTextColor(R.id.widget_source, secondaryTextColor)
            }
            setOnClickPendingIntent(R.id.widget_root, openAppPendingIntent)
        }
        appWidgetManager.updateAppWidget(widgetId, views)
    }

    private fun compactStatus(status: String): String = when (status) {
        "За графіком світло є" -> "Світло є"
        "За графіком можливе відключення" -> "Можливе відключення"
        "Немає даних на цей час." -> "Немає даних"
        "Відкрийте застосунок, щоб оновити графік." -> "Оновіть графік у застосунку."
        "Відкрийте застосунок, щоб вибрати свою чергу." ->
            "Виберіть чергу в застосунку."
        "Power is scheduled to be available" -> "Power available"
        "An outage is possible according to the schedule" -> "Possible outage"
        "No data for this time." -> "No data"
        "Refresh the schedule in the app." -> "Refresh schedule"
        "Choose a queue in the app." -> "Choose queue"
        else -> status
    }
}
