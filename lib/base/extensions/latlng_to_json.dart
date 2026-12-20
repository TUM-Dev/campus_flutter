import 'dart:convert';

import 'package:maplibre_gl/maplibre_gl.dart';

extension LatLngJson on LatLng {
  static String? toJsonString(LatLng? latLng) {
    if (latLng == null) {
      return null;
    } else {
      return const JsonEncoder().convert(latLng.toJson());
    }
  }

  static LatLng fromJsonString(Object value) {
    // Saved stations use a JSON string, but older data can contain a list.
    final coordinates = (value is String ? jsonDecode(value) : value) as List;
    return LatLng(
      (coordinates[0] as num).toDouble(),
      (coordinates[1] as num).toDouble(),
    );
  }
}
