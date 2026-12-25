import 'package:campus_flutter/base/enums/search_category.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/campusComponent/view/event/event_compact_card_view.dart';
import 'package:campus_flutter/searchComponent/viewModels/search_viewmodel.dart';
import 'package:campus_flutter/searchComponent/viewModels/searchableViewModels/event_search_viewmodel.dart';
import 'package:campus_flutter/searchComponent/views/search_result_card_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EventSearchResultView extends ConsumerWidget {
  const EventSearchResultView({super.key, required this.searchVM});

  final Provider<SearchViewModel> searchVM;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SearchResultCardView<EventSearchViewModel, EventSearch>(
      searchCategory: SearchCategory.events,
      searchVM: searchVM,
      searchCategoryVM: eventSearchViewModel,
      body: (eventSearch) {
        final event = eventSearch.event;
        final organizer = eventOrganizerOrSource(event);
        final dateRange = formatEventDateTimeRange(event, context);
        return ListTile(
          leading: EventDateBadge(event: event, width: 44, height: 48),
          title: Text(
            event.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            organizer.isNotEmpty ? '$dateRange · $organizer' : dateRange,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => context.push(eventDetails, extra: event),
        );
      },
    );
  }
}
