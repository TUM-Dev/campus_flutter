import 'dart:convert';
import 'dart:io';

import 'package:campus_flutter/base/enums/user_preference.dart';
import 'package:campus_flutter/base/networking/base/rest_client.dart';
import 'package:campus_flutter/base/networking/cache/cache.dart';
import 'package:campus_flutter/base/networking/cache/cache_entry.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/calendarComponent/viewModels/calendar_viewmodel.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const quality = String.fromEnvironment('TUM_ENV') == 'quality';

  test(
    'calendar export consent is isolated for reads, writes and resets',
    () async {
      const activeKey = quality ? 'calendarSync_quality' : 'calendarSync';
      const otherKey = quality ? 'calendarSync' : 'calendarSync_quality';
      SharedPreferences.setMockInitialValues({otherKey: true});
      final preferences = await SharedPreferences.getInstance();
      final service = UserPreferencesService(preferences);

      expect(service.load(UserPreference.calendarSync), isNull);
      service.save(UserPreference.calendarSync, false);
      expect(service.load(UserPreference.calendarSync), isFalse);
      expect(preferences.getBool(activeKey), isFalse);
      expect(preferences.getBool(otherKey), isTrue);

      service.reset(UserPreference.calendarSync);
      expect(preferences.getBool(activeKey), isNull);
      service.save(UserPreference.calendarSync, false);
      service.resetAll();
      expect(preferences.getBool(activeKey), isNull);
      expect(preferences.getBool(otherKey), isTrue);
    },
  );

  test('only production publishes the calendar and exam widgets', () async {
    const channel = MethodChannel('home_widget');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final now = DateTime.now().toUtc();
    CalendarEvent event(
      String id,
      int day, {
      String? description = 'PRÜFUNGSTERMIN',
      String status = 'CONFIRMED',
    }) {
      final start = now.add(Duration(days: day));
      return CalendarEvent(
        id: id,
        status: status,
        description: description,
        startDate: start,
        endDate: start.add(const Duration(hours: 1)),
        locations: [],
      );
    }

    await CalendarViewModel().updateHomeWidget([
      event('exam', 2),
      event('lecture', 1, description: null),
      event('hidden', 3)..isVisible = false,
      event('canceled', 4, status: 'CANCEL'),
      event('past', -1),
    ]);
    if (quality) {
      expect(calls, isEmpty);
      return;
    }

    final writes = calls.where((call) => call.method == 'saveWidgetData');
    expect(writes.map((call) => call.arguments['id']), [
      'calendar',
      'calendar_save',
    ]);
    final events = jsonDecode(writes.first.arguments['data']) as List;
    expect(events.map((event) => event['nr']), ['lecture', 'exam']);
    expect(
      events.where((event) => event['isExam'] == true).single['nr'],
      'exam',
    );
    expect(events.last['title'], '');
    expect(
      DateTime.parse(events.last['dtstart']),
      now.add(const Duration(days: 2)).toLocal(),
    );
    final updates = calls.where((call) => call.method == 'updateWidget');
    expect(updates.map((call) => call.arguments['ios']), [
      'CalendarWidget',
      'ExamCountdownWidget',
    ]);
  });

  test(
    'clearing the active cache preserves the other database and card key',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'tum_environment_cache_',
      );
      final docs = await Directory(p.join(root.path, 'documents')).create();
      final cacheDir = await Directory(p.join(root.path, 'cache')).create();
      final legacy = await File(p.join(docs.path, 'db.sqlite'))
          .writeAsString('legacy');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => switch (call.method) {
          'getApplicationDocumentsDirectory' => docs.path,
          'getApplicationCacheDirectory' => cacheDir.path,
          'getTemporaryDirectory' => root.path,
          _ => throw UnsupportedError(call.method),
        },
      );
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await root.delete(recursive: true);
      });

      const activeFile = quality ? 'db_quality.sqlite' : 'db.sqlite';
      const otherFile = quality ? 'db.sqlite' : 'db_quality.sqlite';
      const activeKey = quality
          ? 'student_card_cache_key_v1_quality'
          : 'student_card_cache_key_v1';
      const otherKey = quality
          ? 'student_card_cache_key_v1'
          : 'student_card_cache_key_v1_quality';
      const storage = FlutterSecureStorage();
      FlutterSecureStorage.setMockInitialValues({otherKey: 'other-key'});

      final otherDatabase = CacheDatabase.forTesting(
        NativeDatabase(File(p.join(cacheDir.path, otherFile))),
      );
      try {
        final otherCache = Cache(cacheDatabase: otherDatabase);
        otherCache.add('other timetable', 'timetable');
        expect((await otherCache.get('timetable'))?.body, 'other timetable');
      } finally {
        await otherDatabase.close();
      }

      final database = CacheDatabase();
      final client = RestClient(database);
      const cardUrl = 'https://campus.tum.de/tumonline/wbservicesbasic.tumCard';
      try {
        client.cache.add('active card', cardUrl);
        expect((await client.cache.get(cardUrl))?.body, 'active card');
        expect(await File(p.join(cacheDir.path, activeFile)).exists(), isTrue);
        expect(await storage.read(key: activeKey), isNotNull);
        expect(await legacy.exists(), quality);

        await client.clearCache();
        expect(await client.cache.get(cardUrl), isNull);
        expect(await storage.read(key: activeKey), isNull);
        expect(await storage.read(key: otherKey), 'other-key');
      } finally {
        client.dio.close(force: true);
        await database.close();
      }

      final reopened = CacheDatabase.forTesting(
        NativeDatabase(File(p.join(cacheDir.path, otherFile))),
      );
      addTearDown(reopened.close);
      final otherCache = Cache(cacheDatabase: reopened);
      expect((await otherCache.get('timetable'))?.body, 'other timetable');
    },
  );
}
