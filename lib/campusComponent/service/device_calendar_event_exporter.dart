import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart'
    as pb;
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:device_calendar/device_calendar.dart';
import 'package:timezone/timezone.dart' as tz;

class DeviceCalendarPermissionDeniedException implements Exception {
  const DeviceCalendarPermissionDeniedException();
}

/// Copies a single campus event into a user-chosen device calendar.
///
/// Deliberately does NOT write to [CalendarSyncService]'s mapping so automatic
/// TUMonline timetable sync never deletes manually exported campus events.
class DeviceCalendarEventExporter {
  DeviceCalendarEventExporter({DeviceCalendarPlugin? deviceCalendar})
    : _deviceCalendar = deviceCalendar ?? DeviceCalendarPlugin();

  final DeviceCalendarPlugin _deviceCalendar;

  Future<bool> _ensurePermissions() async {
    var result = await _deviceCalendar.hasPermissions();
    if (result.isSuccess && !(result.data ?? false)) {
      result = await _deviceCalendar.requestPermissions();
    }
    if (result.hasErrors) throw result;
    return result.isSuccess && (result.data ?? false);
  }

  Future<List<Calendar>> getWritableCalendars() async {
    final granted = await _ensurePermissions();
    if (!granted) {
      throw const DeviceCalendarPermissionDeniedException();
    }
    final result = await _deviceCalendar.retrieveCalendars();
    if (!result.isSuccess) throw result;
    return (result.data ?? const <Calendar>[])
        .where((calendar) => calendar.id != null && !(calendar.isReadOnly ?? false))
        .toList(growable: false);
  }

  Event mapToDeviceEvent(pb.Event campusEvent, {required String calendarId}) {
    final berlin = tz.getLocation('Europe/Berlin');
    final startUtc = campusEvent.startsAt.toDateTime().toUtc();
    final berlinStart = tz.TZDateTime.from(startUtc, berlin);

    late final tz.TZDateTime start;
    late final tz.TZDateTime end;
    if (campusEvent.dateOnly) {
      // Interpret calendar date in Europe/Berlin so UTC offsets never shift it.
      start = tz.TZDateTime(
        berlin,
        berlinStart.year,
        berlinStart.month,
        berlinStart.day,
      );
      if (campusEvent.hasEndsAt()) {
        final endUtc = campusEvent.endsAt.toDateTime().toUtc();
        final berlinEnd = tz.TZDateTime.from(endUtc, berlin);
        final candidateEnd = tz.TZDateTime(
          berlin,
          berlinEnd.year,
          berlinEnd.month,
          berlinEnd.day,
        );
        end = candidateEnd.isAfter(start)
            ? candidateEnd
            : tz.TZDateTime(
                berlin,
                berlinStart.year,
                berlinStart.month,
                berlinStart.day + 1,
              );
      } else {
        end = tz.TZDateTime(
          berlin,
          berlinStart.year,
          berlinStart.month,
          berlinStart.day + 1,
        );
      }
    } else {
      start = berlinStart;
      if (campusEvent.hasEndsAt()) {
        final candidateEnd = tz.TZDateTime.from(
          campusEvent.endsAt.toDateTime().toUtc(),
          berlin,
        );
        end = candidateEnd.isAfter(start)
            ? candidateEnd
            : start.add(const Duration(hours: 1));
      } else {
        end = start.add(const Duration(hours: 1));
      }
    }

    final plainDescription = plainTextFromHtml(campusEvent.description);
    final link = campusEvent.link.trim();
    final descriptionParts = <String>[
      if (plainDescription.isNotEmpty) plainDescription,
      if (link.isNotEmpty) link,
    ];
    final location = campusEvent.location.trim();

    return Event(
      calendarId,
      title: campusEvent.title,
      start: start,
      end: end,
      allDay: campusEvent.dateOnly,
      description: descriptionParts.isEmpty ? null : descriptionParts.join('\n\n'),
      location: location.isEmpty ? null : location,
      url: link.isEmpty ? null : link,
    );
  }

  Future<bool> exportEvent(
    pb.Event campusEvent, {
    required String calendarId,
  }) async {
    final deviceEvent = mapToDeviceEvent(campusEvent, calendarId: calendarId);
    final result = await _deviceCalendar.createOrUpdateEvent(deviceEvent);
    if (result == null) return false;
    if (result.hasErrors) throw result;
    return result.isSuccess;
  }
}
