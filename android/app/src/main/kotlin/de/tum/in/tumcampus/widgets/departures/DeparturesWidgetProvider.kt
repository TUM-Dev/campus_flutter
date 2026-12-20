package de.tum.`in`.tumcampus.widgets.departures

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import androidx.work.Data
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import de.tum.`in`.tumcampus.MainActivity
import de.tum.`in`.tumcampus.R
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.concurrent.TimeUnit

class DeparturesWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val ACTION_REFRESH = "de.tum.in.tumcampus.REFRESH_DEPARTURES"

        fun schedule(context: Context, id: Int) {
            val request = PeriodicWorkRequest.Builder(DepartureWorker::class.java, 15, TimeUnit.MINUTES)
                .setInputData(Data.Builder().putInt(AppWidgetManager.EXTRA_APPWIDGET_ID, id).build())
                .build()
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                "departures-$id", ExistingPeriodicWorkPolicy.CANCEL_AND_REENQUEUE, request
            )
        }

        internal fun refreshIntent(context: Context, id: Int): PendingIntent {
            val intent = Intent(context, DeparturesWidgetProvider::class.java)
                .setAction(ACTION_REFRESH)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            return PendingIntent.getBroadcast(context, id, intent, PendingIntent.FLAG_IMMUTABLE)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_REFRESH) return super.onReceive(context, intent)

        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        if (id !in context.widgetIds()) return
        if (!context.preferences().contains(id.toString())) context.updateClosest()
        schedule(context, id)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { schedule(context, it) }
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        ids.forEach {
            WorkManager.getInstance(context).cancelUniqueWork("departures-$it")
            context.preferences().edit().remove(it.toString()).apply()
        }
    }
}

class DepartureWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        val context = applicationContext
        val id = inputData.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, -1)
        if (id !in context.widgetIds()) return Result.success()
        val station = context.stationFor(id)
        val trips = runCatching { fetchTrips(station.url) }.getOrNull()
        if (isStopped || id !in context.widgetIds() || station.id != context.stationFor(id).id) return Result.success()

        val now = ZonedDateTime.now(berlin)
        val format = DateTimeFormatter.ofPattern("HH:mm")
        val views = RemoteViews(context.packageName, R.layout.departures_widget)
        val openApp = Intent.makeMainActivity(ComponentName(context, MainActivity::class.java))
        views.setOnClickPendingIntent(R.id.departures_widget,
            PendingIntent.getActivity(context, id, openApp, PendingIntent.FLAG_IMMUTABLE))
        val picker = Intent(context, StationPicker::class.java).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
        views.setOnClickPendingIntent(R.id.station_name,
            PendingIntent.getActivity(context, id, picker, PendingIntent.FLAG_IMMUTABLE))
        views.setOnClickPendingIntent(R.id.refresh_departures, DeparturesWidgetProvider.refreshIntent(context, id))
        views.setTextViewText(R.id.station_name, station.name + " ▾")
        views.setTextViewText(R.id.refresh_departures, now.format(format) + " ↻")
        views.removeAllViews(R.id.trip_list)
        fun addRow(line: String, destination: String, time: String) {
            val row = RemoteViews(context.packageName, R.layout.departure_trip)
            row.setTextViewText(R.id.trip_line, line)
            row.setTextViewText(R.id.trip_destination, destination)
            row.setTextViewText(R.id.trip_time, time)
            views.addView(R.id.trip_list, row)
        }
        val upcoming = trips.orEmpty().filter { it.time.plusMinutes(1).isAfter(now) }.take(3)
        if (upcoming.isEmpty()) {
            addRow("", context.getString(if (trips == null) R.string.departures_error else R.string.departures_empty), "")
        }
        upcoming.forEach { addRow(it.line, it.destination, it.time.format(format)) }
        AppWidgetManager.getInstance(context).updateAppWidget(id, views)
        return Result.success()
    }
}
