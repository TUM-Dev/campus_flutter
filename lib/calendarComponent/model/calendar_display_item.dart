import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';

sealed class CalendarDisplayItem {
  const CalendarDisplayItem();

  DateTime get startDate;
  DateTime get endDate;
  String get subject;
  String get id;
  bool get isAllDay;
}

class PersonalCalendarItem extends CalendarDisplayItem {
  const PersonalCalendarItem(this.event);

  final CalendarEvent event;

  @override
  DateTime get startDate => event.startDate;

  @override
  DateTime get endDate => event.endDate;

  @override
  String get subject => event.subject;

  @override
  String get id => event.id;

  @override
  bool get isAllDay => false;
}

class CampusCalendarItem extends CalendarDisplayItem {
  const CampusCalendarItem(this.event);

  final Event event;

  @override
  DateTime get startDate => eventStartLocal(event);

  @override
  DateTime get endDate {
    final start = startDate;
    final end = eventEndLocal(event);
    if (event.dateOnly) {
      if (end != null && end.isAfter(start)) return end;
      return DateTime(start.year, start.month, start.day, 23, 59);
    }
    if (end != null && end.isAfter(start)) return end;
    return start.add(const Duration(hours: 1));
  }

  @override
  String get subject => event.title;

  @override
  String get id => 'campus-event-${event.id}';

  @override
  bool get isAllDay => event.dateOnly;
}
