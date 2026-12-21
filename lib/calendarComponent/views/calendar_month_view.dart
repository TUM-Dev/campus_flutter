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
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';
import 'package:syncfusion_flutter_core/theme.dart';

class CalendarMonthView extends ConsumerWidget {
  const CalendarMonthView({super.key, required this.calendarController});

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
      child: StreamBuilder(
        stream: ref.watch(calendarViewModel).events,
        builder: (context, snapshot) {
          final personalEvents = snapshot.data ?? const <CalendarEvent>[];
          Widget render(List<Event> campusEvents) => SfDateRangePickerTheme(
            data: const SfDateRangePickerThemeData(
              headerBackgroundColor: Colors.transparent,
              backgroundColor: Colors.transparent,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Keep Syncfusion's default agenda size and leave its scrolling alone.
                final agendaHeight = constraints.maxHeight / 3;
                final calendar = _buildCalendar(
                  context,
                  ref,
                  personalEvents,
                  agendaHeight,
                  campusEvents: campusEvents,
                );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    calendar,
                    Positioned.fill(
                      top: calendar.headerHeight,
                      bottom: agendaHeight,
                      child: _MonthSwipeDetector(controller: calendarController),
                    ),
                  ],
                );
              },
            ),
          );
          if (!showCampus) return render(const []);
          return StreamBuilder<List<Event>?>(
            stream: ref.watch(eventsViewModel).events,
            builder: (context, campusSnapshot) =>
                render(campusSnapshot.data ?? const []),
          );
        },
      ),
    );
  }

  SfCalendar _buildCalendar(
    BuildContext context,
    WidgetRef ref,
    List<CalendarEvent> events,
    double agendaHeight, {
    List<Event> campusEvents = const [],
  }) {
    return SfCalendar(
      view: CalendarView.month,
      controller: calendarController,
      viewNavigationMode: ViewNavigationMode.none,
      monthViewSettings: MonthViewSettings(
        agendaViewHeight: agendaHeight,
        showAgenda: true,
        agendaItemHeight: 75,
        navigationDirection: MonthNavigationDirection.vertical,
      ),
      dataSource: MeetingDataSource(
        events,
        context,
        ref,
        campusEvents: campusEvents,
      ),
      firstDayOfWeek: 1,
      showDatePickerButton: true,
      showNavigationArrow: true,
      headerStyle: const CalendarHeaderStyle(
        backgroundColor: Colors.transparent,
      ),
      onTap: (details) {
        if (details.targetElement == CalendarElement.appointment) {
          getIt<CalendarViewService>().showDetails(details, null, context, ref);
        } else {
          ref.read(selectedDate.notifier).state = (
            details.date,
            CalendarView.month,
          );
        }
      },
      appointmentTimeTextFormat: "HH:mm",
      appointmentBuilder: (context, details) => buildCalendarAppointmentWidget(
        details.appointments.first,
        details.bounds,
        isMonthly: true,
      ),
    );
  }
}

// Syncfusion 35.2.12 subtracts the starting x from the current y on vertical
// drags (#397). Let the controller animate the page once the swipe ends.
class _MonthSwipeDetector extends StatefulWidget {
  const _MonthSwipeDetector({required this.controller});

  final CalendarController controller;

  @override
  State<_MonthSwipeDetector> createState() => _MonthSwipeDetectorState();
}

class _MonthSwipeDetectorState extends State<_MonthSwipeDetector> {
  late double _startY;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // Let taps and long presses reach the calendar underneath.
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: (details) => _startY = details.localPosition.dy,
      onVerticalDragEnd: (details) {
        final height = context.size!.height;
        final distance = details.localPosition.dy - _startY;
        final velocity = details.primaryVelocity ?? 0;
        // Match the calendar's half-page drag and one-page-per-second fling.
        final isLongDrag = distance.abs() >= height / 2;
        if (!isLongDrag && velocity.abs() <= height) return;
        final direction = isLongDrag ? distance : velocity;
        if (direction < 0) {
          widget.controller.forward?.call();
        } else {
          widget.controller.backward?.call();
        }
      },
    );
  }
}
