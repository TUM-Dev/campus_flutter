import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/service/student_club_service.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rxdart/rxdart.dart';

final studentClubViewModel = Provider((ref) => StudentClubViewModel());

class StudentClubViewModel {
  final BehaviorSubject<List<StudentGroupCollection>?> clubCollections =
      BehaviorSubject.seeded(null);
  final BehaviorSubject<List<StudentGroupCollection>?> councilCollections =
      BehaviorSubject.seeded(null);
  final BehaviorSubject<List<StudentGroup>?> suggestions =
      BehaviorSubject.seeded(null);

  final Map<Int64, StudentGroup> _byClubId = {};
  Language? _loadedLanguage;
  Future<void>? _inFlight;
  Language? _inFlightLanguage;

  StudentGroup? groupForClubId(Int64? clubId) {
    if (clubId == null || clubId == Int64.ZERO) return null;
    return _byClubId[clubId];
  }

  /// Deduplicates linked groups by `clubId` and unlinked groups by identity.
  List<StudentGroup> get allDeduplicatedGroups {
    final result = <StudentGroup>[];
    final byClub = <Int64, int>{};
    final byIdentity = <(StudentGroupKind, String, String), int>{};
    final allCollections = [
      ...(clubCollections.value ?? const <StudentGroupCollection>[]),
      ...(councilCollections.value ?? const <StudentGroupCollection>[]),
    ];
    for (final collection in allCollections) {
      for (final group in collection.groups) {
        if (group.hasClubId) {
          final existingIndex = byClub[group.clubId!];
          if (existingIndex != null) {
            result[existingIndex] = result[existingIndex].mergeWith(group);
          } else {
            byClub[group.clubId!] = result.length;
            result.add(group);
          }
        } else {
          final key = (
            group.kind,
            group.parsedName.toLowerCase(),
            group.linkUrl.trim(),
          );
          final existingIndex = byIdentity[key];
          if (existingIndex != null) {
            result[existingIndex] = result[existingIndex].mergeWith(group);
          } else {
            byIdentity[key] = result.length;
            result.add(group);
          }
        }
      }
    }
    return result;
  }

  Future<void> fetchStudentClubs(bool forceRefresh, BuildContext context) {
    return fetchStudentGroups(
      forceRefresh,
      language: campusLanguageForContext(context),
    );
  }

  Future<void> fetchStudentGroups(bool forceRefresh, {Language? language}) {
    if (!forceRefresh &&
        _loadedLanguage == language &&
        clubCollections.value != null &&
        councilCollections.value != null) {
      return Future.value();
    }
    if (!forceRefresh && _inFlight != null && _inFlightLanguage == language) {
      return _inFlight!;
    }
    _inFlightLanguage = language;
    final future = _doFetch(forceRefresh, language);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
        _inFlightLanguage = null;
      }
    });
    return future;
  }

  Future<void> _doFetch(bool forceRefresh, Language? language) async {
    try {
      final value = await StudentClubService.fetchStudentGroups(
        language,
        forceRefresh,
      );
      final clubs = value.$2.studentClubs
          .map(StudentGroupCollection.fromClubCollection)
          .toList(growable: false);
      final councils = value.$2.studentCouncils
          .map(StudentGroupCollection.fromCouncilCollection)
          .toList(growable: false);
      _rebuildClubIdIndex([...clubs, ...councils]);
      _loadedLanguage = language;
      clubCollections.add(clubs);
      councilCollections.add(councils);

      final suggestionPool = allDeduplicatedGroups
          .where((group) => group.coverUrl.trim().isNotEmpty)
          .toList();
      suggestionPool.shuffle();
      suggestions.add(suggestionPool);
    } catch (error, stack) {
      clubCollections.addError(error, stack);
      councilCollections.addError(error, stack);
      suggestions.addError(error, stack);
    }
  }

  @visibleForTesting
  void setGroupsForTesting({
    List<StudentGroupCollection> clubs = const [],
    List<StudentGroupCollection> councils = const [],
    Language? language,
  }) {
    _rebuildClubIdIndex([...clubs, ...councils]);
    _loadedLanguage = language;
    clubCollections.add(clubs);
    councilCollections.add(councils);
    suggestions.add(allDeduplicatedGroups);
  }

  void _rebuildClubIdIndex(List<StudentGroupCollection> allCollections) {
    _byClubId.clear();
    for (final collection in allCollections) {
      for (final group in collection.groups) {
        if (!group.hasClubId) continue;
        final existing = _byClubId[group.clubId!];
        _byClubId[group.clubId!] =
            existing == null ? group : existing.mergeWith(group);
      }
    }
  }
}
