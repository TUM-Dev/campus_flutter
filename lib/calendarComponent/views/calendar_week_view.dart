import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_data_source.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_view_service.dart';
import 'package:campus_flutter/calendarComponent/viewModels/calendar_viewmodel.dart';
import 'package:campus_flutter/calendarComponent/views/calendar_event_view.dart';
import 'package:campus_flutter/calendarComponent/views/calendars_view.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/viewmodel/events_viewmodel.dart';
import 'package:campus_flutter/main.dart';
import 'package:campus_flutter/settingsComponent/views/settings_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';
import 'package:syncfusion_flutter_core/theme.dart';

class CalendarWeekView extends ConsumerWidget {
  const CalendarWeekView({super.key, required this.calendarController});

  final CalendarController calendarController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showCampus = ref.watch(showCampusEventsInCalendar);
    if (showCampus) {
      ref
          .read(eventsViewModel)
          .fetch(false, language: campusLanguageForContext(context));
    }
    return Expanded(
      child: StreamBuilder<List<CalendarEvent>?>(
        stream: ref.watch(calendarViewModel).events,
        builder: (context, snapshot) {
          final personalEvents = snapshot.data ?? const <CalendarEvent>[];
          if (!showCampus) {
            return _buildCalendar(context, ref, personalEvents, const []);
          }
          return StreamBuilder<List<Event>?>(
            stream: ref.watch(eventsViewModel).events,
            builder: (context, campusSnapshot) => _buildCalendar(
              context,
              ref,
              personalEvents,
              campusSnapshot.data ?? const [],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCalendar(
    BuildContext context,
    WidgetRef ref,
    List<CalendarEvent> personalEvents,
    List<Event> campusEvents,
  ) {
    return SfDateRangePickerTheme(
      data: const SfDateRangePickerThemeData(
        headerBackgroundColor: Colors.transparent,
        backgroundColor: Colors.transparent,
      ),
      child: SfCalendar(
        view: ref.read(showWeekends) ? CalendarView.week : CalendarView.workWeek,
        controller: calendarController,
        dataSource: MeetingDataSource(
          personalEvents,
          context,
          ref,
          campusEvents: campusEvents,
        ),
        onTap: (details) {
          if (details.targetElement == CalendarElement.appointment) {
            getIt<CalendarViewService>().showDetails(details, null, context, ref);
          } else {
            ref.read(selectedDate.notifier).state = (
              details.date,
              CalendarView.week,
            );
          }
        },
        firstDayOfWeek: 1,
        showDatePickerButton: true,
        showWeekNumber: true,
        showNavigationArrow: true,
        headerStyle: const CalendarHeaderStyle(
          backgroundColor: Colors.transparent,
        ),
        timeSlotViewSettings: const TimeSlotViewSettings(
          startHour: 7,
          endHour: 22,
          timeFormat: "HH:mm",
        ),
        appointmentBuilder: (context, details) => buildCalendarAppointmentWidget(
          details.appointments.first,
          details.bounds,
        ),
      ),
    );
  }
}
