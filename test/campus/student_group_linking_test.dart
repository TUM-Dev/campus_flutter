import 'dart:convert';

import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/screen/student_group_detail_screen.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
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

final _translations = <String, Map<String, dynamic>>{};

class _Translations extends AssetLoader {
  const _Translations();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      _translations[locale.languageCode]!;
}

class _FakeEvents extends EventsViewModel {
  _FakeEvents(this.clubEvents);
  final List<Event> clubEvents;
  Int64? lastClubId;

  @override
  Future<void> fetch(bool forceRefresh, {Language? language}) async {}

  @override
  Future<List<Event>> fetchClubEvents(
    Int64 clubId, {
    Language? language,
  }) async {
    lastClubId = clubId;
    return clubEvents;
  }
}

class _FakeNews extends NewsViewModel {
  @override
  Future fetch(bool forcedRefresh, {Language? language}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    for (final language in ['en', 'de']) {
      _translations[language] = jsonDecode(
        await rootBundle.loadString('assets/translations/$language.json'),
      ) as Map<String, dynamic>;
    }
  });

  test('deduplicates student councils across schools by clubId', () {
    final vm = StudentClubViewModel();
    addTearDown(() async {
      await vm.clubCollections.close();
      await vm.councilCollections.close();
      await vm.suggestions.close();
    });

    final cit = StudentGroupCollection(
      kind: StudentGroupKind.council,
      title: 'CIT',
      description: '',
      unstableCollectionId: Int64(1),
      groups: [
        StudentGroup.fromCouncil(
          StudentCouncil(
            name: 'MPIC',
            clubId: Int64(42),
            linkedSourceIds: ['10', '11'],
          ),
          collectionTitle: 'CIT',
        ),
      ],
    );
    final nat = StudentGroupCollection(
      kind: StudentGroupKind.council,
      title: 'Natural Sciences',
      description: '',
      unstableCollectionId: Int64(2),
      groups: [
        StudentGroup.fromCouncil(
          StudentCouncil(
            name: 'MPIC',
            description: 'Student Council for Math, Physics, Informatics & Chemistry',
            clubId: Int64(42),
            linkedSourceIds: ['11', '12'],
          ),
          collectionTitle: 'Natural Sciences',
        ),
      ],
    );

    vm.setGroupsForTesting(councils: [cit, nat]);

    final resolved = vm.groupForClubId(Int64(42));
    expect(resolved, isNotNull);
    expect(resolved!.collectionTitles, ['CIT', 'Natural Sciences']);
    expect(resolved.linkedSourceIds, ['10', '11', '12']);
    expect(resolved.description, contains('Math, Physics'));
    expect(vm.groupForClubId(Int64(999)), isNull);
    expect(vm.groupForClubId(Int64.ZERO), isNull);
    expect(vm.allDeduplicatedGroups, hasLength(1));
  });

  testWidgets('unlinked group hides events and news sections', (tester) async {
    final eventsVM = _FakeEvents([]);
    final newsVM = _FakeNews();
    addTearDown(() async {
      await eventsVM.events.close();
      await eventsVM.sources.close();
      await eventsVM.lastFetched.close();
      await newsVM.news.close();
      await newsVM.newsBySource.close();
      await newsVM.sources.close();
      await newsVM.lastFetched.close();
    });

    final unlinked = StudentGroup.fromClub(
      StudentClub(
        name: 'Chess Club',
        description: 'Weekly chess meetups',
        linkUrl: 'https://example.test/chess',
      ),
      collectionTitle: 'Sports',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          eventsViewModel.overrideWithValue(eventsVM),
          newsViewModel.overrideWithValue(newsVM),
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
              home: StudentGroupDetailScreen(group: unlinked),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chess Club'), findsWidgets);
    expect(find.text('Weekly chess meetups'), findsOneWidget);
    expect(find.text('Visit website'), findsOneWidget);
    expect(find.text('Upcoming events'), findsNothing);
    expect(find.text('Latest News'), findsNothing);
    expect(eventsVM.lastClubId, isNull);
  });

  testWidgets(
    'linked group shows club events and only news-capable linked feeds',
    (tester) async {
      final eventsVM = _FakeEvents([
        Event(
          id: Int64(7),
          title: 'Club Hackathon',
          startsAt: Timestamp.fromDateTime(DateTime.utc(2027, 6, 1, 16, 0)),
          clubId: Int64(42),
        ),
      ]);
      final newsVM = _FakeNews();
      // Source 10 is news-capable; source 99 is events_only so absent here.
      newsVM.setSourcesForTesting([
        NewsSource(source: '10', title: 'Club Blog', clubId: Int64(42)),
      ]);
      newsVM.news.add([
        News(
          title: 'We won the competition',
          sourceId: '10',
          sourceTitle: 'Club Blog',
          date: Timestamp.fromDateTime(DateTime.utc(2027, 5, 1)),
          link: 'https://example.test/post',
        ),
        News(
          title: 'Should not appear',
          sourceId: '99',
          sourceTitle: 'Club Calendar',
          date: Timestamp.fromDateTime(DateTime.utc(2027, 5, 2)),
          link: 'https://example.test/event',
        ),
      ]);
      addTearDown(() async {
        await eventsVM.events.close();
        await eventsVM.sources.close();
        await eventsVM.lastFetched.close();
        await newsVM.news.close();
        await newsVM.newsBySource.close();
        await newsVM.sources.close();
        await newsVM.lastFetched.close();
      });

      final linked = StudentGroup.fromClub(
        StudentClub(
          name: 'Robotics Club',
          clubId: Int64(42),
          linkedSourceIds: ['10', '99'],
        ),
        collectionTitle: 'Technology',
      );

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => StudentGroupDetailScreen(group: linked),
          ),
          GoRoute(
            path: eventDetails,
            builder: (_, state) =>
                Scaffold(body: Text('event:${(state.extra as Event).title}')),
          ),
          GoRoute(
            path: news,
            builder: (_, state) =>
                Scaffold(body: Text('news:${state.extra}')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            eventsViewModel.overrideWithValue(eventsVM),
            newsViewModel.overrideWithValue(newsVM),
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

      expect(eventsVM.lastClubId, Int64(42));
      expect(find.text('Club Hackathon'), findsOneWidget);
      expect(find.text('We won the competition'), findsOneWidget);
      expect(find.text('Should not appear'), findsNothing);

      await tester.tap(find.text('See all in News'));
      await tester.pumpAndSettle();
      expect(find.text('news:10'), findsOneWidget);
    },
  );

  testWidgets('tapping a student group card always opens detail screen', (
    tester,
  ) async {
    final group = StudentGroup.fromClub(
      StudentClub(name: 'Drama Club', linkUrl: 'https://example.test/drama'),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: SizedBox(
              width: 180,
              height: 180,
              child: StudentClubCardView(group: group),
            ),
          ),
        ),
        GoRoute(
          path: studentGroup,
          builder: (_, state) => Scaffold(
            body: Text('detail:${(state.extra as StudentGroup).parsedName}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drama Club'));
    await tester.pumpAndSettle();
    expect(find.text('detail:Drama Club'), findsOneWidget);
  });
}
