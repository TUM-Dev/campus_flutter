import 'package:campus_flutter/base/enums/error_handling_view_type.dart';
import 'package:campus_flutter/base/errorHandling/error_handling_router.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/util/delayed_loading_indicator.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/view/event/event_compact_card_view.dart';
import 'package:campus_flutter/campusComponent/view/shared/campus_carousel_inset.dart';
import 'package:campus_flutter/campusComponent/view/shared/campus_section_heading.dart';
import 'package:campus_flutter/campusComponent/viewmodel/events_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/student_club_viewmodel.dart';
import 'package:campus_flutter/homeComponent/view/widget/widget_frame_view.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EventsWidgetView extends ConsumerStatefulWidget {
  const EventsWidgetView({super.key});

  @override
  ConsumerState<EventsWidgetView> createState() => _EventsWidgetViewState();
}

class _EventsWidgetViewState extends ConsumerState<EventsWidgetView> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = campusLanguageForContext(context);
    ref.read(eventsViewModel).fetch(false, language: language);
    ref.read(studentClubViewModel).fetchStudentGroups(false, language: language);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: ref.watch(eventsViewModel).events,
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }
        return WidgetFrameView(
          titleWidget: CampusSectionHeading(
            title: context.tr('events'),
            onMore: () => context.push(events),
          ),
          child: _body(snapshot),
        );
      },
    );
  }

  Widget _body(AsyncSnapshot snapshot) {
    final cardHeight = EventCompactCardView.heightFor(context);
    if (snapshot.hasData) {
      final items = snapshot.data!.take(8).toList(growable: false);
      return SizedBox(
        height: cardHeight,
        child: CampusCarouselInset(
          child: CarouselView(
            itemExtent: 268,
            shrinkExtent: 240,
            itemSnapping: false,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: (index) => context.push(eventDetails, extra: items[index]),
            children: [
              for (final event in items)
                EventCompactCardView(event: event, isCarousel: true),
            ],
          ),
        ),
      );
    } else if (snapshot.hasError) {
      return SizedBox(
        height: cardHeight,
        child: Card(
          child: ErrorHandlingRouter(
            error: snapshot.error!,
            stackTrace: snapshot.stackTrace,
            errorHandlingViewType: ErrorHandlingViewType.textOnly,
            retry: () => ref
                .read(eventsViewModel)
                .fetch(true, language: campusLanguageForContext(context)),
          ),
        ),
      );
    } else {
      return SizedBox(
        height: cardHeight,
        child: Card(
          child: DelayedLoadingIndicator(name: context.tr('events')),
        ),
      );
    }
  }
}
