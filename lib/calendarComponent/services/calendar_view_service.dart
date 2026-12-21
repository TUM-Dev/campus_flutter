import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_display_item.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/calendarComponent/viewModels/calendar_viewmodel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

class CalendarViewService {
  DateTime? minDate(WidgetRef ref) {
    final firstDate = ref
        .read(calendarViewModel)
        .events
        .value
        ?.firstOrNull
        ?.startDate;
    if (firstDate != null) {
      final today = DateTime.now();
      if (firstDate.isBefore(today)) {
        return DateTime(firstDate.year, firstDate.month, firstDate.day);
      } else {
        return DateTime(today.year, today.month, today.day);
      }
    } else {
      return null;
    }
  }

  DateTime? maxDate(WidgetRef ref) {
    final firstDate = ref
        .read(calendarViewModel)
        .events
        .value
        ?.lastOrNull
        ?.endDate;
    if (firstDate != null) {
      return DateTime(firstDate.year, firstDate.month, firstDate.day, 23, 59);
    } else {
      return null;
    }
  }

  void showDetails(
    CalendarTapDetails? details,
    CalendarEvent? event,
    BuildContext context,
    WidgetRef ref,
  ) {
    if (details != null &&
        details.targetElement == CalendarElement.appointment &&
        (details.appointments?.isNotEmpty ?? false)) {
      final first = details.appointments!.first;
      if (first is CampusCalendarItem) {
        context.push(eventDetails, extra: first.event);
        return;
      }
      if (first is PersonalCalendarItem) {
        context.push(calendarDetails, extra: first.event);
        return;
      }
      if (first is CalendarEvent) {
        context.push(calendarDetails, extra: first);
        return;
      }
    } else if (event != null) {
      context.push(calendarDetails, extra: event);
    }
  }
}
