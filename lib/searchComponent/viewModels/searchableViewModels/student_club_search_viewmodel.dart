import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/service/student_club_service.dart';
import 'package:campus_flutter/searchComponent/model/comparison_token.dart';
import 'package:campus_flutter/searchComponent/model/search_exception.dart';
import 'package:campus_flutter/searchComponent/protocols/global_search.dart';
import 'package:campus_flutter/searchComponent/protocols/search_category_viewmodel.dart';
import 'package:campus_flutter/searchComponent/protocols/searchable.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

final studentClubSearchViewModel = Provider(
  (ref) => StudentClubSearchViewModel(),
);

class StudentClubSearchViewModel
    implements SearchCategoryViewModel<StudentClubSearch> {
  @override
  BehaviorSubject<List<StudentClubSearch>?> searchResults =
      BehaviorSubject.seeded(null);

  List<StudentClubSearch> studentClubData = [];

  @override
  Future search({bool forcedRefresh = false, required String query}) async {
    if (studentClubData.isEmpty || forcedRefresh) {
      return StudentClubService.fetchStudentGroups(null, forcedRefresh).then(
        (value) {
          final merged = <StudentGroup>[];
          final byClub = <Int64, int>{};
          final byIdentity = <(StudentGroupKind, String, String), int>{};
          final collections = [
            ...value.$2.studentClubs.map(
              StudentGroupCollection.fromClubCollection,
            ),
            ...value.$2.studentCouncils.map(
              StudentGroupCollection.fromCouncilCollection,
            ),
          ];
          for (final collection in collections) {
            for (final group in collection.groups) {
              if (group.hasClubId) {
                final existingIndex = byClub[group.clubId!];
                if (existingIndex != null) {
                  merged[existingIndex] = merged[existingIndex].mergeWith(group);
                } else {
                  byClub[group.clubId!] = merged.length;
                  merged.add(group);
                }
              } else {
                final key = (
                  group.kind,
                  group.parsedName.toLowerCase(),
                  group.linkUrl.trim(),
                );
                final existingIndex = byIdentity[key];
                if (existingIndex != null) {
                  merged[existingIndex] = merged[existingIndex].mergeWith(group);
                } else {
                  byIdentity[key] = merged.length;
                  merged.add(group);
                }
              }
            }
          }
          studentClubData = merged
              .map(StudentClubSearch.new)
              .toList(growable: false);
          _search(query);
        },
        onError: (Object error, StackTrace stack) =>
            searchResults.addError(error, stack),
      );
    } else {
      _search(query);
    }
  }

  void _search(String query) {
    final results = GlobalSearch.tokenSearch(query, studentClubData);
    if (results == null) {
      searchResults.addError(SearchException.empty(searchQuery: query));
    } else {
      searchResults.add(results);
    }
  }

  @override
  void clearSearch() {
    searchResults.add(null);
  }
}

class StudentClubSearch extends Searchable {
  final StudentGroup group;

  StudentClubSearch(this.group);

  @override
  List<ComparisonToken> get comparisonTokens => [
    ComparisonToken(value: group.parsedName),
    if (group.parsedDescription.isNotEmpty)
      ComparisonToken(value: group.parsedDescription),
  ];
}
