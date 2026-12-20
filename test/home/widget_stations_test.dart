import 'dart:convert';
import 'dart:io';

import 'package:campus_flutter/base/enums/campus.dart';
import 'package:campus_flutter/base/networking/apis/hnvDeparturesApi/hnv_departures_api.dart';
import 'package:campus_flutter/base/networking/apis/mvvDeparturesApi/mvv_departures_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native widgets use the campus stations and departure endpoints', () {
    final stations = [
      for (final campus in Campus.values)
        for (final station in campus.allStations)
          {
            'id': station.apiName,
            'name': station.name,
            if (station.apiName == campus.defaultStation.apiName) ...{
              'lat': campus.location.latitude,
              'lon': campus.location.longitude,
            },
            'url':
                (campus.usesHnvApi
                        ? HnvDeparturesApi(
                            station: station.apiName,
                            walkingTime: null,
                          )
                        : MvvDeparturesApi(
                            station: station.apiName,
                            walkingTime: null,
                          ))
                    .asURL()
                    .toString(),
          },
    ];
    final file = File('widget-data/stations.json');
    if (Platform.environment['UPDATE_WIDGET_STATIONS'] == '1') {
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent("  ").convert(stations)}\n',
      );
    }
    expect(
      jsonDecode(file.readAsStringSync()),
      stations,
      reason: 'Run UPDATE_WIDGET_STATIONS=1 flutter test test/home/widget_stations_test.dart',
    );
  });
}
