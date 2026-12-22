import 'dart:io';

import 'package:campus_flutter/base/enums/user_preference.dart';
import 'package:campus_flutter/base/networking/base/rest_client.dart';
import 'package:campus_flutter/base/networking/cache/cache.dart';
import 'package:campus_flutter/base/networking/cache/cache_entry.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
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

  test('calendar updates publish the home widget only in production', () async {
    const channel = MethodChannel('home_widget');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await CalendarViewModel().updateHomeWidget([]);
    expect(
      calls
          .where((call) => call.method != 'getWidgetData')
          .map((call) => call.method),
      quality ? isEmpty : ['saveWidgetData', 'saveWidgetData', 'updateWidget'],
    );
    if (quality) expect(calls, isEmpty);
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
