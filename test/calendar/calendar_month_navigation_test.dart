import 'package:campus_flutter/calendarComponent/viewModels/calendar_viewmodel.dart';
import 'package:campus_flutter/calendarComponent/views/calendar_month_view.dart';
import 'package:campus_flutter/settingsComponent/views/settings_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

Future<CalendarController> pumpMonthView(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1194, 834));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final controller = CalendarController()..displayDate = DateTime(2026, 1, 15);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        calendarViewModel.overrideWithValue(
          CalendarViewModel()..events.add([]),
        ),
        showHiddenCalendarEntries.overrideWith((ref) => false),
      ],
      child: MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: Column(
            children: [CalendarMonthView(calendarController: controller)],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('right-side iPad swipes go back and forward one month', (
    tester,
  ) async {
    final controller = await pumpMonthView(tester);

    await tester.dragFrom(const Offset(1100, 130), const Offset(0, 340));
    await tester.pumpAndSettle();
    expect(
      DateUtils.isSameMonth(controller.displayDate, DateTime(2025, 12)),
      isTrue,
    );

    await tester.dragFrom(const Offset(1100, 470), const Offset(0, -340));
    await tester.pumpAndSettle();
    expect(
      DateUtils.isSameMonth(controller.displayDate, DateTime(2026, 1)),
      isTrue,
    );
  });

  testWidgets('short drags stay put while a quick fling changes month', (
    tester,
  ) async {
    final controller = await pumpMonthView(tester);
    await tester.dragFrom(const Offset(1100, 320), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(controller.displayDate!.month, 1);

    await tester.flingFrom(const Offset(100, 320), const Offset(0, -80), 1200);
    await tester.pumpAndSettle();
    expect(controller.displayDate!.month, 2);
  });

  testWidgets('date taps reach the grid and agenda drags do not page', (
    tester,
  ) async {
    final controller = await pumpMonthView(tester);
    const cell = Offset(1100, 300);
    final date = controller.getCalendarDetailsAtOffset!(cell)!.date;
    expect(date, isNotNull);
    await tester.tapAt(cell);
    await tester.pumpAndSettle();
    expect(controller.selectedDate, date);

    await tester.dragFrom(const Offset(1100, 730), const Offset(0, -340));
    await tester.pumpAndSettle();
    expect(controller.displayDate!.month, 1);
  });
}
