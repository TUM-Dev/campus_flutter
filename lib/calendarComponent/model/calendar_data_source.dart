import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_display_item.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/settingsComponent/views/settings_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

class MeetingDataSource extends CalendarDataSource {
  final BuildContext context;
  final WidgetRef ref;

  MeetingDataSource(
    List<CalendarEvent> source,
    this.context,
    this.ref, {
    List<Event> campusEvents = const [],
  }) {
    final visiblePersonal = !ref.read(showHiddenCalendarEntries)
        ? source.where((element) => element.isVisible ?? true)
        : source;
    appointments = <CalendarDisplayItem>[
      for (final item in visiblePersonal) PersonalCalendarItem(item),
      for (final event in campusEvents) CampusCalendarItem(event),
    ];
  }

  CalendarDisplayItem _itemAt(int index) =>
      appointments![index] as CalendarDisplayItem;

  @override
  DateTime getStartTime(int index) => _itemAt(index).startDate;

  @override
  DateTime getEndTime(int index) => _itemAt(index).endDate;

  @override
  String getSubject(int index) => _itemAt(index).subject;

  @override
  Object getId(int index) => _itemAt(index).id;

  @override
  bool isAllDay(int index) => _itemAt(index).isAllDay;

  @override
  Color getColor(int index) {
    final item = _itemAt(index);
    return switch (item) {
      PersonalCalendarItem(:final event) => event.getColor(),
      CampusCalendarItem() =>
        Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF4DB6AC)
            : const Color(0xFF00796B),
    };
  }
}
