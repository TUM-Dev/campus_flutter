package de.tum.`in`.tumcampus.widgets.departures

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.ArrayAdapter
import android.widget.ListView
import de.tum.`in`.tumcampus.R
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject

internal data class Station(val id: String, val name: String, val url: String, val campus: Location?)

internal fun Context.stations(): List<Station> {
    val data = JSONArray(assets.open("stations.json").bufferedReader().use { it.readText() })
    return List(data.length()) { index ->
        val item = data.getJSONObject(index)
        val campus = if (item.has("lat")) Location("campus").apply {
            latitude = item.getDouble("lat")
            longitude = item.getDouble("lon")
        } else null
        Station(item.getString("id"), item.getString("name"), item.getString("url"), campus)
    }
}

internal fun Context.widgetIds(): IntArray = AppWidgetManager.getInstance(this)
    .getAppWidgetIds(ComponentName(this, DeparturesWidgetProvider::class.java))

internal fun Context.preferences() = getSharedPreferences("departureWidgets", Context.MODE_PRIVATE)

internal fun Context.stationFor(id: Int): Station {
    val stops = stations()
    val fixed = preferences().getString(id.toString(), null)
    stops.firstOrNull { it.id == fixed }?.let { return it }

    // The app and foreground refreshes share the most recent campus ID.
    val data = HomeWidgetPlugin.getData(this).getString("departureStations", null)
    val settings = data?.let { JSONObject(it) }
    val campus = settings?.optString("closest", "1000460") ?: "1000460"
    val selected = settings?.optJSONObject("choices")?.optString(campus, campus)
    return stops.firstOrNull { it.id == selected } ?: stops.firstOrNull { it.id == campus }
        ?: stops.first { it.id == "1000460" }
}

// Use the same last-known location policy as the app. A foreground tap can
// update Closest without requesting background location access.
private fun Activity.updateClosest() {
    if (checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED) return
    val manager = getSystemService(LocationManager::class.java) ?: return
    val location = manager.getProviders(true).mapNotNull { provider ->
        runCatching { manager.getLastKnownLocation(provider) }.getOrNull()
    }.maxByOrNull { it.elapsedRealtimeNanos } ?: return
    val nearest = stations().filter { it.campus != null }
        .minByOrNull { location.distanceTo(requireNotNull(it.campus)) } ?: return
    val shared = HomeWidgetPlugin.getData(this)
    val data = JSONObject(shared.getString("departureStations", null) ?: "{}")
    data.put("closest", nearest.id)
    shared.edit().putString("departureStations", data.toString()).apply()
}

class RefreshDepartures : Activity() {
    override fun onResume() {
        super.onResume()
        val widgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, -1)
        if (widgetId in widgetIds()) {
            if (!preferences().contains(widgetId.toString())) updateClosest()
            DeparturesWidgetProvider.schedule(this, widgetId)
        }
        finish()
    }
}

class StationPicker : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        val widgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        if (widgetId !in widgetIds()) {
            finish()
            return
        }

        title = getString(R.string.departures_station)
        val stops = stations()
        val labels = listOf(getString(R.string.departures_closest)) + stops.map { it.name }
        val selected = preferences().getString(widgetId.toString(), null)
        setContentView(ListView(this).apply {
            choiceMode = ListView.CHOICE_MODE_SINGLE
            adapter = ArrayAdapter(this@StationPicker, android.R.layout.simple_list_item_single_choice, labels)
            setItemChecked(stops.indexOfFirst { it.id == selected } + 1, true)
            setOnItemClickListener { _, _, index, _ ->
                preferences().edit().putString(widgetId.toString(), stops.getOrNull(index - 1)?.id).apply()
                if (index == 0) updateClosest()
                DeparturesWidgetProvider.schedule(context, widgetId)
                setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
                finish()
            }
        })
    }
}
