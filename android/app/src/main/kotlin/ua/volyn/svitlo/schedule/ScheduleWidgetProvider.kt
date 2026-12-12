package ua.volyn.svitlo.schedule

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class ScheduleWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val openAppIntent = Intent(context, MainActivity::class.java)
        val openAppPendingIntent = PendingIntent.getActivity(
            context,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(
                context.packageName,
                R.layout.svitlo_schedule_widget,
            ).apply {
                setTextViewText(
                    R.id.widget_queue,
                    widgetData.getString("queue", "Чергу не обрано"),
                )
                setTextViewText(
                    R.id.widget_status,
                    widgetData.getString(
                        "status",
                        "Відкрийте застосунок, щоб вибрати свою чергу.",
                    ),
                )
                setTextViewText(
                    R.id.widget_next_change,
                    widgetData.getString("nextChange", ""),
                )
                val source = widgetData.getString("source", "").orEmpty()
                val updatedAt = widgetData.getString("updatedAt", "").orEmpty()
                setTextViewText(
                    R.id.widget_source,
                    listOf(source, updatedAt.takeIf { it.isNotEmpty() })
                        .filterNotNull()
                        .joinToString(" · ")
                        .ifEmpty { "Оновлюється з відкритого застосунку" },
                )
                setOnClickPendingIntent(R.id.widget_root, openAppPendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
