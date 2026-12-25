import 'package:campus_flutter/base/enums/error_handling_view_type.dart';
import 'package:campus_flutter/base/errorHandling/error_handling_router.dart';
import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/util/card_with_padding.dart';
import 'package:campus_flutter/base/util/delayed_loading_indicator.dart';
import 'package:campus_flutter/base/util/seperated_list.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/campusComponent/view/event/event_compact_card_view.dart';
import 'package:campus_flutter/campusComponent/view/shared/campus_section_heading.dart';
import 'package:campus_flutter/campusComponent/viewmodel/events_viewmodel.dart';
import 'package:campus_flutter/homeComponent/view/widget/widget_frame_view.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EventsHomeWidgetView extends ConsumerStatefulWidget {
  const EventsHomeWidgetView({super.key});

  @override
  ConsumerState<EventsHomeWidgetView> createState() =>
      _EventsHomeWidgetViewState();
}

class _EventsHomeWidgetViewState extends ConsumerState<EventsHomeWidgetView> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ref
        .read(eventsViewModel)
        .fetch(false, language: campusLanguageForContext(context));
  }

  @override
  Widget build(BuildContext context) {
    return WidgetFrameView(
      titleWidget: CampusSectionHeading(
        title: context.tr('events'),
        onMore: () => context.push(events),
      ),
      child: StreamBuilder<List<Event>?>(
        stream: ref.watch(eventsViewModel).events,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            final upcoming = snapshot.data!.take(3).toList(growable: false);
            if (upcoming.isEmpty) {
              return CardWithPadding(
                child: Center(child: Text(context.tr('noUpcomingEvents'))),
              );
            }
            return Card(
              clipBehavior: Clip.antiAlias,
              child: SeparatedList.widgets(
                widgets: [
                  for (final event in upcoming) _EventHomeRow(event: event),
                ],
              ),
            );
          } else if (snapshot.hasError) {
            return CardWithPadding(
              child: ErrorHandlingRouter(
                error: snapshot.error!,
                stackTrace: snapshot.stackTrace,
                errorHandlingViewType: ErrorHandlingViewType.textOnly,
                retry: () => ref
                    .read(eventsViewModel)
                    .fetch(true, language: campusLanguageForContext(context)),
              ),
            );
          } else {
            return CardWithPadding(
              child: DelayedLoadingIndicator(name: context.tr('events')),
            );
          }
        },
      ),
    );
  }
}

class _EventHomeRow extends StatelessWidget {
  const _EventHomeRow({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final organizer = eventOrganizerOrSource(event);
    final time = formatEventTimeOnly(event, context);
    final subtitle = organizer.isNotEmpty ? '$time · $organizer' : time;
    return ListTile(
      dense: true,
      leading: EventDateBadge(event: event, width: 44, height: 48),
      title: Text(
        event.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: () => context.push(eventDetails, extra: event),
    );
  }
}
