package de.tum.`in`.tumcampus.widgets.departures

import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.ZoneId
import java.time.ZonedDateTime

internal val berlin = ZoneId.of("Europe/Berlin")
internal data class Trip(val line: String, val destination: String, val time: ZonedDateTime)

internal fun fetchTrips(url: String): List<Trip> {
    val connection = URL(url).openConnection() as HttpURLConnection
    try {
        connection.connectTimeout = 8000
        connection.readTimeout = 8000
        connection.useCaches = false
        return connection.inputStream.bufferedReader().use { parseTrips(it.readText()) }
    } finally {
        connection.disconnect()
    }
}

internal fun parseTrips(json: String): List<Trip> {
    val list = JSONObject(json).get("departureList")
    val value = if (list is JSONObject) list.opt("departure") else list
    val rows = if (value is JSONArray) value else JSONArray().put(value)
    fun date(fields: JSONObject?): ZonedDateTime? = fields?.let {
        runCatching {
            ZonedDateTime.of(it.getInt("year"), it.getInt("month"), it.getInt("day"),
                it.getInt("hour"), it.getInt("minute"), 0, 0, berlin)
        }.getOrNull()
    }
    return (0 until rows.length()).mapNotNull { index ->
        val row = rows.optJSONObject(index) ?: return@mapNotNull null
        val service = row.optJSONObject("servingLine") ?: return@mapNotNull null
        val time = date(row.optJSONObject("realDateTime")) ?: date(row.optJSONObject("dateTime"))
            ?: return@mapNotNull null
        Trip(service.optString("number"), service.optString("direction"), time)
    }.sortedBy { it.time }
}
