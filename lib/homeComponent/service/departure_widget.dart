import 'dart:convert';

import 'package:campus_flutter/base/enums/campus.dart';
import 'package:campus_flutter/base/enums/user_preference.dart';
import 'package:campus_flutter/base/services/location_service.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
import 'package:campus_flutter/homeComponent/model/departures_preference.dart';
import 'package:campus_flutter/main.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:home_widget/home_widget.dart';

DeparturesPreference readDepartureStations() {
  try {
    final data = getIt<UserPreferencesService>().load(
      UserPreference.departuresPreferences,
    );
    if (data is String) return DeparturesPreference.fromJson(jsonDecode(data));
  } catch (_) {
    // A malformed entry falls back to the campus station.
  }
  return DeparturesPreference(preferences: {});
}

Future<Campus> closestDepartureCampus() async {
  final location = await LocationService.getLastKnown();
  if (location == null) return Campus.garching;
  double distance(Campus campus) => Geolocator.distanceBetween(
    campus.location.latitude,
    campus.location.longitude,
    location.latitude,
    location.longitude,
  );
  return Campus.values.reduce((a, b) => distance(a) < distance(b) ? a : b);
}

// Share station IDs only. Native refreshes can use the last resolved choice
// when the OS restricts access to location in the background.
Future<void> syncDepartureWidget() async {
  try {
    final closest = await closestDepartureCampus();
    final saved = readDepartureStations().preferences;
    final choices = {
      for (final campus in Campus.values)
        campus.defaultStation.apiName:
            (saved[campus] ?? campus.defaultStation).apiName,
    };
    final data = jsonEncode({
      'closest': closest.defaultStation.apiName,
      'choices': choices,
    });
    if (await HomeWidget.getWidgetData<String>('departureStations') == data) {
      return;
    }
    await HomeWidget.saveWidgetData<String>('departureStations', data);
    await HomeWidget.updateWidget(
      iOSName: 'DeparturesWidget',
      androidName: 'widgets.departures.DeparturesWidgetProvider',
    );
  } catch (error) {
    debugPrint('Could not update the departures widget: $error');
  }
}
