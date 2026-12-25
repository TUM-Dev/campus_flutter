import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/campusComponent/service/events_service.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

final eventsViewModel = Provider((ref) => EventsViewModel());

class EventsViewModel {
  final BehaviorSubject<List<Event>?> events = BehaviorSubject.seeded(null);
  final BehaviorSubject<List<NewsSource>?> sources = BehaviorSubject.seeded(
    null,
  );
  final BehaviorSubject<DateTime?> lastFetched = BehaviorSubject.seeded(null);

  Language? _loadedLanguage;
  Future<void>? _inFlight;
  Language? _inFlightLanguage;

  Future<void> fetch(bool forceRefresh, {Language? language}) {
    if (!forceRefresh &&
        _loadedLanguage == language &&
        events.value != null &&
        sources.value != null) {
      return Future.value();
    }
    if (!forceRefresh && _inFlight != null && _inFlightLanguage == language) {
      return _inFlight!;
    }
    _inFlightLanguage = language;
    final future = _doFetch(language);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
        _inFlightLanguage = null;
      }
    });
    return future;
  }

  Future<void> _doFetch(Language? language) async {
    try {
      final eventsFuture = EventsService.fetchEvents(language: language);
      final sourcesFuture = EventsService.fetchEventSources(language: language)
          .then<(DateTime, List<NewsSource>)?>(
            (value) => value,
            onError: (_) => null,
          );
      final eventsResult = await eventsFuture;
      final sourcesResult = await sourcesFuture;

      final sorted = List<Event>.of(eventsResult.$2)
        ..sort((a, b) {
          final cmp = a.startsAt.toDateTime().compareTo(
            b.startsAt.toDateTime(),
          );
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });

      _loadedLanguage = language;
      lastFetched.add(eventsResult.$1);
      if (sourcesResult != null) {
        sources.add(sourcesResult.$2);
      } else if (sources.value == null) {
        sources.add(const []);
      }
      events.add(sorted);
    } catch (error, stack) {
      events.addError(error, stack);
    }
  }

  Future<List<Event>> fetchClubEvents(Int64 clubId, {Language? language}) async {
    final result = await EventsService.fetchEvents(
      clubId: clubId,
      language: language,
    );
    return List<Event>.of(result.$2)
      ..sort((a, b) {
        final cmp = a.startsAt.toDateTime().compareTo(b.startsAt.toDateTime());
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
  }
}
