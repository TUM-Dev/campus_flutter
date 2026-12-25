import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Backend stores `date_only` timestamps at `Europe/Berlin` midnight.
DateTime eventStartInBerlin(Event event) {
  final utc = event.startsAt.toDateTime().toUtc();
  try {
    final berlin = tz.getLocation('Europe/Berlin');
    final shifted = tz.TZDateTime.from(utc, berlin);
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  } catch (_) {
    return utc.toLocal();
  }
}

DateTime eventStartLocal(Event event) =>
    event.dateOnly ? eventStartInBerlin(event) : event.startsAt.toDateTime().toLocal();

DateTime? eventEndLocal(Event event) {
  if (!event.hasEndsAt()) return null;
  if (event.dateOnly) {
    final utc = event.endsAt.toDateTime().toUtc();
    try {
      final berlin = tz.getLocation('Europe/Berlin');
      final shifted = tz.TZDateTime.from(utc, berlin);
      return DateTime(
        shifted.year,
        shifted.month,
        shifted.day,
        shifted.hour,
        shifted.minute,
        shifted.second,
      );
    } catch (_) {
      return utc.toLocal();
    }
  }
  return event.endsAt.toDateTime().toLocal();
}

bool isEventOngoing(Event event, DateTime now) {
  final start = eventStartLocal(event);
  final end = eventEndLocal(event);
  if (event.dateOnly) {
    if (end != null) {
      final today = DateUtils.dateOnly(now);
      final startDay = DateUtils.dateOnly(start);
      final endDay = DateUtils.dateOnly(end);
      return !today.isBefore(startDay) && !today.isAfter(endDay);
    }
    return DateUtils.isSameDay(start, now);
  }
  return !start.isAfter(now) && end != null && end.isAfter(now);
}

String eventOrganizerOrSource(Event event) {
  final organizer = event.organizer.trim();
  if (organizer.isNotEmpty) return organizer;
  return event.sourceTitle.trim();
}

String formatEventTimeOnly(Event event, BuildContext context) {
  if (event.dateOnly) return context.tr('allDay');
  final locale = context.locale.languageCode;
  final start = eventStartLocal(event);
  final timeFmt = DateFormat.Hm(locale);
  final end = eventEndLocal(event);
  if (end != null && DateUtils.isSameDay(start, end)) {
    return '${timeFmt.format(start)}–${timeFmt.format(end)}';
  }
  return timeFmt.format(start);
}

String formatEventDateTimeRange(Event event, BuildContext context) {
  final locale = context.locale.languageCode;
  final start = eventStartLocal(event);
  final end = eventEndLocal(event);
  final dateFmt = DateFormat('EEE, d MMM', locale);
  final timeFmt = DateFormat.Hm(locale);

  if (event.dateOnly) {
    if (end != null && !DateUtils.isSameDay(start, end)) {
      return '${dateFmt.format(start)} – ${dateFmt.format(end)} · ${context.tr('allDay')}';
    }
    return '${dateFmt.format(start)} · ${context.tr('allDay')}';
  }

  if (end == null) {
    return '${dateFmt.format(start)} · ${timeFmt.format(start)}';
  }
  if (DateUtils.isSameDay(start, end)) {
    return '${dateFmt.format(start)} · ${timeFmt.format(start)}–${timeFmt.format(end)}';
  }
  return '${dateFmt.format(start)}, ${timeFmt.format(start)} – ${dateFmt.format(end)}, ${timeFmt.format(end)}';
}

String formatEventSectionLabel(
  Event event,
  DateTime now,
  BuildContext context,
) {
  if (isEventOngoing(event, now)) return context.tr('ongoing');
  final startDay = DateUtils.dateOnly(eventStartLocal(event));
  final today = DateUtils.dateOnly(now);
  final tomorrow = DateUtils.addDaysToDate(today, 1);
  if (startDay == today) return context.tr('today');
  if (startDay == tomorrow) return context.tr('tomorrow');
  return DateFormat('EEEE, d MMMM', context.locale.languageCode)
      .format(startDay);
}

String eventSectionSortKey(Event event, DateTime now) {
  if (isEventOngoing(event, now)) return '0000-00-00';
  final day = DateUtils.dateOnly(eventStartLocal(event));
  final y = day.year.toString().padLeft(4, '0');
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Converts sanitized HTML from imported event feeds into readable plain text.
String plainTextFromHtml(String raw) {
  if (raw.trim().isEmpty) return '';
  var normalized = raw
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</(p|div|li|h[1-6])>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ');
  // Decode HTML entities and strip tags cleanly without relying on a DOM.
  normalized = normalized.replaceAll(RegExp(r'<[^>]*>'), '');
  normalized = _decodeHtmlEntities(normalized);
  return normalized
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

String _decodeHtmlEntities(String input) {
  return input
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAllMapped(
        RegExp(r'&#(\d+);'),
        (m) => String.fromCharCode(int.parse(m.group(1)!)),
      )
      .replaceAllMapped(
        RegExp(r'&#x([0-9a-fA-F]+);'),
        (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
      );
}
