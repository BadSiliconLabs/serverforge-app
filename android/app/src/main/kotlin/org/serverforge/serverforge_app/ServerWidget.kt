package org.serverforge.serverforge_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** The home-screen widget: the watched server's state, written by the app's background check. */
class ServerWidget : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val ok = widgetData.getBoolean("w_ok", true)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.server_widget).apply {
                setTextViewText(R.id.w_name, widgetData.getString("w_name", "serverforge"))
                setTextViewText(R.id.w_state, widgetData.getString("w_state", "Turn on alerts in the app (Account)"))
                setTextViewText(R.id.w_detail, widgetData.getString("w_detail", ""))
                setTextViewText(R.id.w_when, widgetData.getString("w_when", ""))
                setInt(R.id.w_dot, "setColorFilter", if (ok) 0xFF34D399.toInt() else 0xFFFF5D5D.toInt())
                setOnClickPendingIntent(R.id.w_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
