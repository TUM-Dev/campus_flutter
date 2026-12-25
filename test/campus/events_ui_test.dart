import 'dart:convert';

import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/screen/event_details_screen.dart';
import 'package:campus_flutter/campusComponent/screen/events_screen.dart';
import 'package:campus_flutter/campusComponent/screen/news_screen.dart';
import 'package:campus_flutter/campusComponent/service/device_calendar_event_exporter.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/campusComponent/viewmodel/events_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/news_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/student_club_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:protobuf/well_known_types/google/protobuf/timestamp.pb.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final _translations = <String, Map<String, dynamic>>{};

class _Translations extends AssetLoader {
  const _Translations();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      _translations[locale.languageCode]!;
}

class _FakeEvents extends EventsViewModel {
  @override
  Future<void> fetch(bool forceRefresh, {Language? language}) async {}
}

class _FakeClubs extends StudentClubViewModel {
  @override
  Future<void> fetchStudentGroups(
    bool forceRefresh, {
    Language? language,
  }) async {}
}

class _FakeNews extends NewsViewModel {
  @override
  Future fetch(bool forcedRefresh, {Language? language}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    for (final language in ['en', 'de']) {
      _translations[language] = jsonDecode(
        await rootBundle.loadString('assets/translations/$language.json'),
      ) as Map<String, dynamic>;
    }
  });

  test('plainTextFromHtml strips markup and decodes entities', () {
    expect(
      plainTextFromHtml('<p>Hello &amp; welcome!<br/>Line 2</p><ul><li>One</li></ul>'),
      'Hello & welcome!\nLine 2\n\n• One',
    );
  });

  test('DeviceCalendarEventExporter preserves dateOnly Berlin calendar date', () {
    final exporter = DeviceCalendarEventExporter();
    final berlin = tz.getLocation('Europe/Berlin');
    // 2027-06-15 00:00 CEST = 2027-06-14 22:00 UTC.
    final berlinMidnightUtc = tz.TZDateTime(berlin, 2027, 6, 15).toUtc();
    final mapped = exporter.mapToDeviceEvent(
      Event(
        title: 'All Day Fair',
        startsAt: Timestamp.fromDateTime(berlinMidnightUtc),
        dateOnly: true,
        location: 'Garching',
        description: '<p>Join us &amp; explore</p>',
        link: 'https://example.test/fair',
      ),
      calendarId: 'cal-1',
    );

    expect(mapped.allDay, isTrue);
    expect(mapped.start!.year, 2027);
    expect(mapped.start!.month, 6);
    expect(mapped.start!.day, 15);
    expect(mapped.end!.day, 16);
    expect(mapped.location, 'Garching');
    expect(mapped.description, contains('Join us & explore'));
    expect(mapped.description, contains('https://example.test/fair'));
    expect(mapped.url.toString(), 'https://example.test/fair');
  });

  testWidgets('EventsScreen filters by Student Groups and sourceId', (
    tester,
  ) async {
    final eventsVM = _FakeEvents();
    final clubsVM = _FakeClubs();
    eventsVM.sources.add([NewsSource(source: '5', title: 'TUM Calendar')]);
    eventsVM.events.add([
      Event(
        id: Int64(1),
        title: 'Club Meetup',
        startsAt: Timestamp.fromDateTime(DateTime.utc(2027, 6, 1, 16, 0)),
        clubId: Int64(42),
      ),
      Event(
        id: Int64(2),
        title: 'University Lecture',
        startsAt: Timestamp.fromDateTime(DateTime.utc(2027, 6, 1, 18, 0)),
        sourceId: '5',
        sourceTitle: 'TUM Calendar',
      ),
    ]);
    addTearDown(() async {
      await eventsVM.events.close();
      await eventsVM.sources.close();
      await eventsVM.lastFetched.close();
      await clubsVM.clubCollections.close();
      await clubsVM.councilCollections.close();
      await clubsVM.suggestions.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          eventsViewModel.overrideWithValue(eventsVM),
          studentClubViewModel.overrideWithValue(clubsVM),
        ],
        child: EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('de')],
          startLocale: const Locale('en'),
          saveLocale: false,
          path: 'unused',
          assetLoader: const _Translations(),
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: [
                ...GlobalMaterialLocalizations.delegates,
                ...context.localizationDelegates,
              ],
              home: const EventsScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Club Meetup'), findsOneWidget);
    expect(find.text('University Lecture'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Student groups'));
    await tester.pumpAndSettle();
    expect(find.text('Club Meetup'), findsOneWidget);
    expect(find.text('University Lecture'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'TUM Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Club Meetup'), findsNothing);
    expect(find.text('University Lecture'), findsOneWidget);
  });

  testWidgets('EventDetailsScreen cross-links group and location', (
    tester,
  ) async {
    final clubsVM = _FakeClubs();
    clubsVM.setGroupsForTesting(
      clubs: [
        StudentGroupCollection(
          kind: StudentGroupKind.club,
          title: 'Tech',
          description: '',
          unstableCollectionId: Int64(1),
          groups: [
            StudentGroup.fromClub(
              StudentClub(name: 'Robotics Lab', clubId: Int64(42)),
            ),
          ],
        ),
      ],
    );
    addTearDown(() async {
      await clubsVM.clubCollections.close();
      await clubsVM.councilCollections.close();
      await clubsVM.suggestions.close();
    });

    final event = Event(
      id: Int64(1),
      title: 'Open House',
      startsAt: Timestamp.fromDateTime(DateTime.utc(2027, 6, 15, 0, 0)),
      dateOnly: true,
      location: 'MW 0001',
      clubId: Int64(42),
      organizer: 'Robotics Lab',
      sourceId: '5',
      sourceTitle: 'Tech Events',
    );

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => EventDetailsScreen(event: event),
        ),
        GoRoute(
          path: studentGroup,
          builder: (_, state) => Scaffold(
            body: Text('group:${(state.extra as StudentGroup).parsedName}'),
          ),
        ),
        GoRoute(
          path: roomSearch,
          builder: (_, state) => Scaffold(body: Text('room:${state.extra}')),
        ),
        GoRoute(
          path: events,
          builder: (_, state) => Scaffold(body: Text('source:${state.extra}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [studentClubViewModel.overrideWithValue(clubsVM)],
        child: EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('de')],
          startLocale: const Locale('en'),
          saveLocale: false,
          path: 'unused',
          assetLoader: const _Translations(),
          child: Builder(
            builder: (context) => MaterialApp.router(
              routerConfig: router,
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: [
                ...GlobalMaterialLocalizations.delegates,
                ...context.localizationDelegates,
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('All day'), findsOneWidget);

    await tester.tap(find.text('Robotics Lab'));
    await tester.pumpAndSettle();
    expect(find.text('group:Robotics Lab'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('MW 0001'));
    await tester.pumpAndSettle();
    expect(find.text('room:MW 0001'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tech Events'));
    await tester.pumpAndSettle();
    expect(find.text('source:5'), findsOneWidget);
  });

  testWidgets('NewsScreen shows linked student group banner on club tab', (
    tester,
  ) async {
    final newsVM = _FakeNews();
    final clubsVM = _FakeClubs();
    newsVM.setSourcesForTesting([
      NewsSource(source: '10', title: 'Club Blog', clubId: Int64(42)),
    ]);
    newsVM.newsBySource.add({
      '10': [
        News(
          title: 'Blog Post',
          sourceId: '10',
          sourceTitle: 'Club Blog',
          date: Timestamp.fromDateTime(DateTime.utc(2027, 5, 1)),
          link: 'https://example.test/blog',
        ),
      ],
    });
    clubsVM.setGroupsForTesting(
      clubs: [
        StudentGroupCollection(
          kind: StudentGroupKind.club,
          title: 'Tech',
          description: '',
          unstableCollectionId: Int64(1),
          groups: [
            StudentGroup.fromClub(
              StudentClub(name: 'Robotics Lab', clubId: Int64(42)),
            ),
          ],
        ),
      ],
    );
    addTearDown(() async {
      await newsVM.news.close();
      await newsVM.newsBySource.close();
      await newsVM.sources.close();
      await newsVM.lastFetched.close();
      await clubsVM.clubCollections.close();
      await clubsVM.councilCollections.close();
      await clubsVM.suggestions.close();
    });

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const NewsScreen(initialSourceId: '10'),
        ),
        GoRoute(
          path: studentGroup,
          builder: (_, state) => Scaffold(
            body: Text('group:${(state.extra as StudentGroup).parsedName}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          newsViewModel.overrideWithValue(newsVM),
          studentClubViewModel.overrideWithValue(clubsVM),
        ],
        child: EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('de')],
          startLocale: const Locale('en'),
          saveLocale: false,
          path: 'unused',
          assetLoader: const _Translations(),
          child: Builder(
            builder: (context) => MaterialApp.router(
              routerConfig: router,
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: [
                ...GlobalMaterialLocalizations.delegates,
                ...context.localizationDelegates,
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Robotics Lab'), findsOneWidget);
    await tester.tap(find.text('Robotics Lab'));
    await tester.pumpAndSettle();
    expect(find.text('group:Robotics Lab'), findsOneWidget);
  });
}
