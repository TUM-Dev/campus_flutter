import '../helpers/networking_fakes.dart';

import 'dart:io';

import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_api_exception.dart';
import 'package:campus_flutter/base/networking/base/rest_client.dart';
import 'package:campus_flutter/base/networking/cache/cache_entry.dart';
import 'package:campus_flutter/base/networking/cache/rest_cache_interceptor.dart';
import 'package:campus_flutter/main.dart';
import 'package:campus_flutter/studentCardComponent/model/card_availability.dart';
import 'package:campus_flutter/studentCardComponent/services/employee_card_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

ResponseBody _xml(String data, [int status = 200]) => ResponseBody.fromString(
  data,
  status,
  headers: {
    Headers.contentTypeHeader: ['text/xml; charset=utf-8'],
  },
);

String _fixture(String scenario) =>
    File('test/fixtures/employee_card_$scenario.xml').readAsStringSync();

/// Runs the request through the app's own REST client and XML decoder.
void main() {
  late RestClient client;
  late MemoryCache cache;
  late CacheDatabase database;

  setUp(() {
    database = CacheDatabase();
    cache = MemoryCache();
    client = RestClient(database)..cache = cache;
    client.dio.interceptors.clear();
    client.dio.interceptors.add(RestCacheInterceptor(cache: cache));
    getIt.registerSingleton<RestClient>(client);
  });
  tearDown(() async {
    client.dio.close(force: true);
    await database.close();
    getIt.unregister<RestClient>();
  });

  void respond(ResponseBody Function(RequestOptions) reply) =>
      client.dio.httpClientAdapter = StubAdapter(reply);

  test('requests the staff card and decodes the response', () async {
    late Uri requested;
    respond((options) {
      requested = options.uri;
      return _xml(_fixture('two_orgs'));
    });

    final (fetched, cards) = await EmployeeCardService.fetchEmployeeCard(true);

    expect(requested.path, endsWith('/wbservicesbasic.tumCardEmployee'));
    expect(cards.single.organisations, hasLength(2));
    expect(isEmployeeCardStale(fetched, DateTime.now()), isFalse);
  });

  test('during an outage the cached card keeps its original age', () async {
    respond((_) => _xml(_fixture('two_orgs')));
    await EmployeeCardService.fetchEmployeeCard(true);
    final entry = cache.entries.entries.single;
    final eightDaysAgo = DateTime.now().subtract(const Duration(days: 8));
    cache.entries[entry.key] = entry.value.copyWith(saved: eightDaysAgo);
    respond((_) => _xml('<html>maintenance</html>', 503));

    final (fetched, cards) = await EmployeeCardService.fetchEmployeeCard(true);

    expect(cards, hasLength(1));
    expect(fetched, eightDaysAgo);
    expect(isEmployeeCardStale(fetched, DateTime.now()), isTrue);
  });

  test('losing the entitlement replaces the cached card', () async {
    respond((_) => _xml(_fixture('two_orgs')));
    await EmployeeCardService.fetchEmployeeCard(true);
    respond((_) => _xml(_fixture('none')));

    final (_, cards) = await EmployeeCardService.fetchEmployeeCard(true);

    expect(cards, isEmpty);
    expect(cache.entries.values.single.body, isNot(contains('Musterfrau')));
  });

  test('TUMonline errors are reported as such', () async {
    respond(
      (_) => _xml(
        '<?xml version="1.0" encoding="utf-8"?>'
        '<error><message>Token ist ungültig!</message></error>',
      ),
    );

    await expectLater(
      EmployeeCardService.fetchEmployeeCard(true),
      throwsA(isA<TumOnlineApiException>()),
    );
  });
}
