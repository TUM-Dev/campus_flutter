import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/campusComponent/service/events_service.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/searchComponent/model/comparison_token.dart';
import 'package:campus_flutter/searchComponent/model/search_exception.dart';
import 'package:campus_flutter/searchComponent/protocols/global_search.dart';
import 'package:campus_flutter/searchComponent/protocols/search_category_viewmodel.dart';
import 'package:campus_flutter/searchComponent/protocols/searchable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

final eventSearchViewModel = Provider((ref) => EventSearchViewModel());

class EventSearchViewModel implements SearchCategoryViewModel<EventSearch> {
  @override
  BehaviorSubject<List<EventSearch>?> searchResults = BehaviorSubject.seeded(
    null,
  );

  List<EventSearch> eventData = [];

  @override
  Future search({bool forcedRefresh = false, required String query}) async {
    if (eventData.isEmpty || forcedRefresh) {
      return EventsService.fetchEvents().then(
        (value) {
          eventData = value.$2.map(EventSearch.new).toList(growable: false);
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
    final results = GlobalSearch.tokenSearch(query, eventData);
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

class EventSearch extends Searchable {
  EventSearch(this.event);

  final Event event;

  @override
  List<ComparisonToken> get comparisonTokens => [
    ComparisonToken(value: event.title),
    if (event.organizer.trim().isNotEmpty)
      ComparisonToken(value: event.organizer),
    if (event.location.trim().isNotEmpty)
      ComparisonToken(value: event.location),
    if (event.sourceTitle.trim().isNotEmpty)
      ComparisonToken(value: event.sourceTitle),
    if (event.description.trim().isNotEmpty)
      ComparisonToken(value: plainTextFromHtml(event.description)),
  ];
}
