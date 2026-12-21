import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_data_source.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_display_item.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_view_service.dart';
import 'package:campus_flutter/settingsComponent/views/settings_view.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:protobuf/well_known_types/google/protobuf/timestamp.pb.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

void main() {
  testWidgets(
    'MeetingDataSource combines personal and campus events with all-day flag',
    (tester) async {
      final personal = CalendarEvent(
        id: 'lec-1',
        title: 'Linear Algebra',
        status: 'confirmed',
        locations: const [],
        startDate: DateTime(2027, 5, 14, 10, 0),
        endDate: DateTime(2027, 5, 14, 12, 0),
      )..isVisible = true;

      final allDayCampus = Event(
        id: Int64(10),
        title: 'Career Day',
        startsAt: Timestamp.fromDateTime(DateTime.utc(2027, 5, 14, 0, 0)),
        dateOnly: true,
      );
      final timedCampus = Event(
        id: Int64(11),
        title: 'Coding Night',
        startsAt: Timestamp.fromDateTime(DateTime.utc(2027, 5, 14, 16, 0)),
      );

      late MeetingDataSource source;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [showHiddenCalendarEntries.overrideWith((ref) => false)],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                source = MeetingDataSource(
                  [personal],
                  context,
                  ref,
                  campusEvents: [allDayCampus, timedCampus],
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(source.appointments, hasLength(3));
      expect(source.appointments![0], isA<PersonalCalendarItem>());
      expect(source.isAllDay(0), isFalse);
      expect(source.getSubject(0), personal.subject);

      expect(source.appointments![1], isA<CampusCalendarItem>());
      expect(source.isAllDay(1), isTrue);
      expect(source.getSubject(1), 'Career Day');

      expect(source.appointments![2], isA<CampusCalendarItem>());
      expect(source.isAllDay(2), isFalse);
      expect(
        source.getEndTime(2).difference(source.getStartTime(2)),
        const Duration(hours: 1),
      );
    },
  );

  testWidgets('CalendarViewService routes campus events to eventDetails', (
    tester,
  ) async {
    final campusEvent = Event(id: Int64(9), title: 'Summer Fest');
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Consumer(
            builder: (context, ref, _) => ElevatedButton(
              onPressed: () => CalendarViewService().showDetails(
                CalendarTapDetails(
                  [CampusCalendarItem(campusEvent)],
                  DateTime(2027, 7, 1),
                  CalendarElement.appointment,
                  null,
                ),
                null,
                context,
                ref,
              ),
              child: const Text('tap'),
            ),
          ),
        ),
        GoRoute(
          path: eventDetails,
          builder: (_, state) =>
              Scaffold(body: Text('event:${(state.extra as Event).title}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.tap(find.text('tap'));
    await tester.pumpAndSettle();
    expect(find.text('event:Summer Fest'), findsOneWidget);
  });
}
