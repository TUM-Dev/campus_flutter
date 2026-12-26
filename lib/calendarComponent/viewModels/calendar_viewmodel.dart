import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:campus_flutter/base/enums/user_preference.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_config.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_editing.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_recurrence.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_preference_service.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_service.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_sync_service.dart';
import 'package:campus_flutter/main.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:rxdart/rxdart.dart';
import 'package:uuid/uuid.dart';

final calendarViewModel = Provider((ref) => CalendarViewModel());

class CalendarViewModel {
  final BehaviorSubject<List<CalendarEvent>?> events = BehaviorSubject.seeded(
    null,
  );
  final BehaviorSubject<DateTime?> lastFetched = BehaviorSubject.seeded(null);
  final BehaviorSubject<bool> isLoading = BehaviorSubject.seeded(false);
  final BehaviorSubject<(List<CalendarEvent>, List<CalendarEvent>)?>
  widgetEvents = BehaviorSubject.seeded(null);

  /// Optional export/widget failures must not replace the fetched timetable.
  final BehaviorSubject<Object?> integrationErrors = BehaviorSubject.seeded(
    null,
  );

  Future<void> _updateIntegrations(List<CalendarEvent> events) async {
    integrationErrors.add(null);
    for (final action in [
      () => updateHomeWidget(events),
      () => _syncToDeviceCalendar(events),
    ]) {
      try {
        await action();
      } catch (error, stack) {
        integrationErrors.addError(error, stack);
      }
    }
  }

  Future<void> fetch(bool forcedRefresh) async {
    isLoading.add(true);
    try {
      final response = await CalendarService.fetchCalendar(forcedRefresh);
      lastFetched.add(response.$1);
      response.$2.removeWhere((element) => element.isCanceled);
      getIt<CalendarPreferenceService>().loadPreferences();
      for (var element in response.$2) {
        final eventColor = getIt<CalendarPreferenceService>()
            .getColorPreference(element.lvNr ?? element.id);
        if (eventColor != null) {
          element.setColor(eventColor);
        }

        final eventVisibility = getIt<CalendarPreferenceService>()
            .getVisibilityPreference(element.lvNr ?? element.id);
        if (eventVisibility != null) {
          element.isVisible = eventVisibility;
        }
      }
      events.add(response.$2);
      unawaited(_updateIntegrations(response.$2));
    } catch (error, stack) {
      events.addError(error, stack);
    } finally {
      isLoading.add(false);
    }
  }

  Future<void> _updateHomeWidgetSafely(List<CalendarEvent> events) async {
    try {
      await updateHomeWidget(events);
    } catch (error, stack) {
      integrationErrors.addError(error, stack);
    }
  }

  Future<void> updateHomeWidget(List<CalendarEvent> calendarEvents) async {
    if (TumOnlineConfig.isQuality) return;

    final now = DateTime.now();
    final visible =
        calendarEvents
            .where(
              (event) =>
                  event.isVisible != false &&
                  !event.isCanceled &&
                  event.endDate.isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));

    await HomeWidget.saveWidgetData(
      "calendar",
      jsonEncode([
        for (final event in visible)
          {
            ...event.toJson(),
            "title": event.title ?? "",
            "dtstart": event.startDate.toLocal().toIso8601String(),
            "dtend": event.endDate.toLocal().toIso8601String(),
            if (event.isExam) "isExam": true,
          },
      ]),
    );
    await HomeWidget.saveWidgetData("calendar_save", now.toIso8601String());
    await refreshHomeWidgets();
  }

  static Future<void> refreshHomeWidgets() async {
    await Future.wait([
      HomeWidget.updateWidget(
        iOSName: "CalendarWidget",
        androidName: "widgets.calendar.CalendarWidgetProvider",
      ),
      HomeWidget.updateWidget(
        iOSName: "ExamCountdownWidget",
        androidName: "widgets.calendar.ExamCountdownWidgetProvider",
      ),
    ]);
  }

  (CalendarEvent?, List<CalendarEvent>) getWidgetEvents() {
    CalendarEvent? leftColumn;
    List<CalendarEvent> rightColumn = [];

    final filteredEvents =
        events.value
            ?.where(
              (element) =>
                  element.startDate.isAfter(DateTime.now()) &&
                  (element.isVisible ?? true),
            )
            .toList() ??
        [];
    filteredEvents.sort((a, b) => a.startDate.compareTo(b.startDate));
    final currentDate = DateTime.now();
    final currentDay = DateTime(
      currentDate.year,
      currentDate.month,
      currentDate.day,
    );

    for (CalendarEvent event in filteredEvents) {
      final dateToCheck = DateTime(
        event.startDate.year,
        event.startDate.month,
        event.startDate.day,
      );
      if (dateToCheck == currentDay && leftColumn == null) {
        leftColumn = event;
      } else if (rightColumn.length < 2 &&
          (rightColumn.firstOrNull == null ||
              rightColumn.first.startDate.isBefore(event.startDate))) {
        rightColumn.add(event);
      } else {
        continue;
      }
    }

    return (leftColumn, rightColumn);
  }

  List<CalendarEvent> getSeriesSiblings(String seriesId) {
    final siblingIds = getIt<CalendarPreferenceService>()
        .getSeriesEventIds(seriesId)
        .toSet();
    return (events.value ?? []).where((e) => siblingIds.contains(e.id)).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
  }

  CalendarSeriesResolution resolveSeries(CalendarEvent event) {
    final preferenceService = getIt<CalendarPreferenceService>();
    final explicitSeriesId = preferenceService.getSeriesId(event.id);
    if (explicitSeriesId != null) {
      return CalendarSeriesResolution(
        seriesId: explicitSeriesId,
        siblings: getSeriesSiblings(explicitSeriesId),
      );
    }

    final inferredSiblings = _inferSeriesSiblings(event);
    if (inferredSiblings.length > 1) {
      // Persist so inference only runs once per series.
      final newSeriesId = const Uuid().v4();
      for (final sibling in inferredSiblings) {
        preferenceService.saveSeriesId(sibling.id, newSeriesId);
      }
      return CalendarSeriesResolution(
        seriesId: newSeriesId,
        siblings: inferredSiblings,
      );
    }

    return CalendarSeriesResolution(siblings: inferredSiblings);
  }

  bool isSeriesEvent(CalendarEvent event) {
    return resolveSeries(event).count > 1;
  }

  int getSeriesEventCount(CalendarEvent event) {
    return resolveSeries(event).count;
  }

  Future<void> deleteCustomCalendarEvent(CalendarEvent event) async {
    await CalendarService.deleteCalendarEvent(event.id);
    getIt<CalendarPreferenceService>().removeEventPreferences([event.id]);
    await fetch(true);
  }

  Future<void> deleteRecurringSeries(CalendarEvent event) async {
    final preferenceService = getIt<CalendarPreferenceService>();
    final resolution = resolveSeries(event);
    if (!resolution.isSeries) {
      await deleteCustomCalendarEvent(event);
      return;
    }

    final eventIdsToDelete = resolution.siblings.map((sibling) => sibling.id);
    final originalEvents = resolution.siblings;
    final snapshots = {
      for (final calendarEvent in originalEvents)
        calendarEvent.id: _capturePreferenceSnapshot(
          preferenceService,
          calendarEvent.id,
        ),
    };

    if (eventIdsToDelete.isEmpty) return;

    final deletedIds = <String>[];
    try {
      for (final eventId in eventIdsToDelete) {
        await CalendarService.deleteCalendarEvent(eventId);
        deletedIds.add(eventId);
      }
    } catch (_) {
      await _restoreDeletedSeriesEvents(
        preferenceService,
        originalEvents.where(
          (calendarEvent) => deletedIds.contains(calendarEvent.id),
        ),
        snapshots,
      );
      await fetch(true);
      rethrow;
    }

    preferenceService.removeEventPreferences(deletedIds);
    await fetch(true);
  }

  List<CalendarEvent> _inferSeriesSiblings(CalendarEvent event) {
    if (!_isEligibleForSeriesInference(event)) {
      return [event];
    }

    final candidates =
        (events.value ?? [])
            .where((candidate) => _matchesSeriesSignature(event, candidate))
            .toList()
          ..sort((left, right) => left.startDate.compareTo(right.startDate));

    if (candidates.length < 2) {
      return [event];
    }

    final targetIndex = candidates.indexWhere(
      (candidate) => candidate.id == event.id,
    );
    if (targetIndex == -1) {
      return [event];
    }

    List<CalendarEvent> bestRun = [event];
    for (final recurrenceType in const [
      RecurrenceType.daily,
      RecurrenceType.weekly,
      RecurrenceType.biweekly,
      RecurrenceType.monthly,
    ]) {
      for (int startIndex = 0; startIndex <= targetIndex; startIndex++) {
        final run = _buildRecurringRun(candidates, startIndex, recurrenceType);
        final containsTarget = run.any((candidate) => candidate.id == event.id);
        if (!containsTarget || run.length < 2) {
          continue;
        }
        if (run.length > bestRun.length) {
          bestRun = run;
        }
      }
    }

    return bestRun;
  }

  static const int _maxConsecutiveGaps = 2;

  List<CalendarEvent> _buildRecurringRun(
    List<CalendarEvent> candidates,
    int startIndex,
    RecurrenceType recurrenceType,
  ) {
    final anchor = candidates[startIndex];
    final run = <CalendarEvent>[anchor];
    int slotOffset = 1;
    int consecutiveGaps = 0;

    for (int index = startIndex + 1; index < candidates.length;) {
      final expectedDate = _expectedDate(
        anchor.startDate,
        slotOffset,
        recurrenceType,
      );
      final candidateDate = DateUtils.dateOnly(candidates[index].startDate);
      final comparison = candidateDate.compareTo(expectedDate);

      if (comparison == 0) {
        run.add(candidates[index]);
        slotOffset++;
        consecutiveGaps = 0;
        index++;
        continue;
      }

      if (comparison > 0) {
        // The candidate is past the expected slot — the slot is empty.
        consecutiveGaps++;
        if (consecutiveGaps > _maxConsecutiveGaps) {
          break;
        }
        slotOffset++;
        // Don't advance index — re-check this candidate against the next slot.
        continue;
      }

      // comparison < 0: candidate is before expected date, skip it.
      index++;
    }

    return run;
  }

  bool _isEligibleForSeriesInference(CalendarEvent event) {
    return !event.hasLectureDetailsLink &&
        (event.url == null || event.url!.trim().isEmpty);
  }

  bool _matchesSeriesSignature(CalendarEvent anchor, CalendarEvent candidate) {
    return _isEligibleForSeriesInference(candidate) &&
        anchor.title?.trim() == candidate.title?.trim() &&
        (anchor.description?.trim().isEmpty ?? true) ==
            (candidate.description?.trim().isEmpty ?? true) &&
        (anchor.description?.trim() ?? '') ==
            (candidate.description?.trim() ?? '') &&
        anchor.duration == candidate.duration &&
        anchor.startDate.hour == candidate.startDate.hour &&
        anchor.startDate.minute == candidate.startDate.minute &&
        anchor.endDate.hour == candidate.endDate.hour &&
        anchor.endDate.minute == candidate.endDate.minute &&
        _sameLocations(anchor.locations, candidate.locations);
  }

  bool _sameLocations(List<String> left, List<String> right) {
    if (left.length != right.length) {
      return false;
    }

    for (int index = 0; index < left.length; index++) {
      if (left[index].trim() != right[index].trim()) {
        return false;
      }
    }

    return true;
  }

  DateTime _expectedDate(
    DateTime anchor,
    int offset,
    RecurrenceType recurrenceType,
  ) {
    final dateOnly = DateUtils.dateOnly(anchor);

    return switch (recurrenceType) {
      RecurrenceType.daily => addCalendarDays(dateOnly, offset),
      RecurrenceType.weekly => addCalendarDays(dateOnly, 7 * offset),
      RecurrenceType.biweekly => addCalendarDays(dateOnly, 14 * offset),
      RecurrenceType.monthly => _addMonths(dateOnly, offset),
      RecurrenceType.none => dateOnly,
    };
  }

  DateTime _addMonths(DateTime date, int months) {
    final targetMonth = date.month + months;
    final year = date.year + (targetMonth - 1) ~/ 12;
    final month = (targetMonth - 1) % 12 + 1;
    final lastDay = DateUtils.getDaysInMonth(year, month);
    return DateTime(year, month, date.day.clamp(1, lastDay));
  }

  _EventPreferenceSnapshot _capturePreferenceSnapshot(
    CalendarPreferenceService preferenceService,
    String eventId,
  ) {
    return _EventPreferenceSnapshot(
      color: preferenceService.getColorPreference(eventId),
      isVisible: preferenceService.getVisibilityPreference(eventId),
      seriesId: preferenceService.getSeriesId(eventId),
    );
  }

  Future<void> _restoreDeletedSeriesEvents(
    CalendarPreferenceService preferenceService,
    Iterable<CalendarEvent> eventsToRestore,
    Map<String, _EventPreferenceSnapshot> snapshots,
  ) async {
    final restoredOriginalIds = <String>[];

    for (final calendarEvent in eventsToRestore) {
      try {
        final response = await CalendarService.createCalendarEvent(
          AddedCalendarEvent(
            title: calendarEvent.title ?? '-',
            annotation: calendarEvent.description,
            from: calendarEvent.startDate,
            to: calendarEvent.endDate,
          ),
        );

        final snapshot = snapshots[calendarEvent.id];
        if (snapshot != null) {
          if (snapshot.color != null) {
            preferenceService.saveColorPreference(
              response.eventId,
              snapshot.color!,
            );
          }
          if (snapshot.isVisible != null) {
            preferenceService.saveVisibilityPreference(
              response.eventId,
              snapshot.isVisible!,
            );
          }
          if (snapshot.seriesId != null) {
            preferenceService.saveSeriesId(
              response.eventId,
              snapshot.seriesId!,
            );
          }
        }
        restoredOriginalIds.add(calendarEvent.id);
      } catch (error) {
        log(
          'Failed to restore deleted series event ${calendarEvent.id}: $error',
        );
      }
    }

    if (restoredOriginalIds.isNotEmpty) {
      preferenceService.removeEventPreferences(restoredOriginalIds);
    }
  }

  void setEventColor(String key, Color color, {bool notifyListeners = true}) {
    getIt<CalendarPreferenceService>().saveColorPreference(key, color);
    final elements = events.value;
    elements?.forEach((element) {
      if (element.lvNr == key || element.id == key) {
        element.setColor(color);
      }
    });
    if (notifyListeners) {
      notifyEventChanges();
    }
  }

  void notifyEventChanges() {
    final elements = events.value;
    events.add(elements);
    unawaited(_updateHomeWidgetSafely(events.value ?? []));
  }

  void toggleEventVisibility(String key) {
    var preference = getIt<CalendarPreferenceService>().getVisibilityPreference(
      key,
    );

    if (preference != null) {
      preference = !preference;
    } else {
      preference = false;
    }

    getIt<CalendarPreferenceService>().saveVisibilityPreference(
      key,
      preference,
    );

    final elements = events.value;
    elements?.forEach((element) {
      if (element.lvNr == key || element.id == key) {
        element.isVisible = preference;
      }
    });
    events.add(elements);
    unawaited(_updateHomeWidgetSafely(events.value ?? []));
  }

  int getTabPreference() {
    return (getIt<UserPreferencesService>().load(UserPreference.calendarTab)
            as int?) ??
        0;
  }

  void saveTabPreference(int currentTab) {
    getIt<UserPreferencesService>().save(
      UserPreference.calendarTab,
      currentTab,
    );
  }

  void resetPreferences() {
    _resetEventColors();
    _resetVisibility();
  }

  void _resetEventColors() {
    final elements = events.value;
    elements?.forEach((element) => element.setColor(null));
    events.add(elements);
    unawaited(_updateHomeWidgetSafely(events.value ?? []));
  }

  void _resetVisibility() {
    final elements = events.value;
    elements?.forEach((element) => element.setColor(null));
    events.add(elements);
    unawaited(_updateHomeWidgetSafely(events.value ?? []));
  }

  Future<void> _syncToDeviceCalendar(List<CalendarEvent> calendarEvents) async {
    final isSyncEnabled =
        getIt<UserPreferencesService>().load(UserPreference.calendarSync)
            as bool? ??
        false;
    if (!isSyncEnabled) return;

    final syncService = getIt<CalendarSyncService>();
    final result = await syncService.syncEvents(calendarEvents);
    _checkSyncResult(result);
  }

  Future<bool> enableCalendarSync() async {
    final syncService = getIt<CalendarSyncService>();
    final granted = await syncService.requestPermissions();
    if (!granted) return false;

    // Trigger an initial sync with current events
    final currentEvents = events.value;
    if (currentEvents != null) {
      _checkSyncResult(await syncService.syncEvents(currentEvents));
    }
    getIt<UserPreferencesService>().save(UserPreference.calendarSync, true);
    return true;
  }

  void _checkSyncResult(SyncResult result) {
    if (result.failures.isNotEmpty) {
      final original = result.failures.first;
      Error.throwWithStackTrace(original.error, original.stack);
    }
    if (result.hasError) throw result;
  }

  Future<void> disableCalendarSync() async {
    final syncService = getIt<CalendarSyncService>();
    await syncService.removeSyncedCalendar();
    getIt<UserPreferencesService>().save(UserPreference.calendarSync, false);
  }
}

class _EventPreferenceSnapshot {
  final Color? color;
  final bool? isVisible;
  final String? seriesId;

  const _EventPreferenceSnapshot({
    required this.color,
    required this.isVisible,
    required this.seriesId,
  });
}

class CalendarSeriesResolution {
  final String? seriesId;
  final List<CalendarEvent> siblings;

  const CalendarSeriesResolution({this.seriesId, required this.siblings});

  bool get isSeries => siblings.length > 1;
  bool get isExplicit => seriesId != null;
  int get count => siblings.length;
}
