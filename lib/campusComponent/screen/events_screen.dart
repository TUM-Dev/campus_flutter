import 'dart:math' as math;

import 'package:campus_flutter/base/enums/error_handling_view_type.dart';
import 'package:campus_flutter/base/errorHandling/error_handling_router.dart';
import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/util/delayed_loading_indicator.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/campusComponent/view/event/event_compact_card_view.dart';
import 'package:campus_flutter/campusComponent/viewmodel/events_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/student_club_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key, this.initialSourceId});

  final String? initialSourceId;

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

enum _EventsFilterKind { all, studentGroups, source }

class _EventsScreenState extends ConsumerState<EventsScreen> {
  late _EventsFilterKind _filterKind;
  String? _selectedSourceId;
  Locale? _locale;

  @override
  void initState() {
    super.initState();
    if (widget.initialSourceId != null && widget.initialSourceId!.isNotEmpty) {
      _filterKind = _EventsFilterKind.source;
      _selectedSourceId = widget.initialSourceId;
    } else {
      _filterKind = _EventsFilterKind.all;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = context.locale;
    if (_locale != locale) {
      _locale = locale;
      final language = campusLanguageForLocale(locale);
      ref.read(eventsViewModel).fetch(false, language: language);
      ref
          .read(studentClubViewModel)
          .fetchStudentGroups(false, language: language);
    }
  }

  Future<void> _refresh() async {
    final language = campusLanguageForContext(context);
    await ref.read(eventsViewModel).fetch(true, language: language);
  }

  List<Event> _applyFilter(List<Event> all) {
    switch (_filterKind) {
      case _EventsFilterKind.all:
        return all;
      case _EventsFilterKind.studentGroups:
        return all.where((event) => event.hasClubId()).toList(growable: false);
      case _EventsFilterKind.source:
        return all
            .where((event) => event.sourceId == _selectedSourceId)
            .toList(growable: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(eventsViewModel);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('events')),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: context.tr('refresh'),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          StreamBuilder<List<NewsSource>?>(
            stream: vm.sources,
            builder: (context, snapshot) => _filterBar(snapshot.data ?? const []),
          ),
          Expanded(
            child: StreamBuilder<List<Event>?>(
              stream: vm.events,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.6,
                        child: ErrorHandlingRouter(
                          error: snapshot.error!,
                          stackTrace: snapshot.stackTrace,
                          errorHandlingViewType:
                              ErrorHandlingViewType.fullScreenNoImage,
                          retry: _refresh,
                        ),
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return Center(
                    child: DelayedLoadingIndicator(name: context.tr('events')),
                  );
                }
                final filtered = _applyFilter(snapshot.data!);
                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.55,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_outlined,
                                size: 48,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                context.tr('noUpcomingEvents'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return _groupedList(filtered);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterBar(List<NewsSource> sources) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget chip({
      required String label,
      required bool selected,
      required VoidCallback onSelected,
    }) => FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      color: WidgetStatePropertyAll(
        selected ? colors.primary : theme.cardTheme.color ?? colors.surface,
      ),
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
      ),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? colors.onPrimary : colors.onSurface,
      ),
      onSelected: (_) => onSelected(),
    );

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          chip(
            label: context.tr('allEvents'),
            selected: _filterKind == _EventsFilterKind.all,
            onSelected: () => setState(() {
              _filterKind = _EventsFilterKind.all;
              _selectedSourceId = null;
            }),
          ),
          const SizedBox(width: 8),
          chip(
            label: context.tr('studentGroups'),
            selected: _filterKind == _EventsFilterKind.studentGroups,
            onSelected: () => setState(() {
              _filterKind = _EventsFilterKind.studentGroups;
              _selectedSourceId = null;
            }),
          ),
          for (final source in sources) ...[
            const SizedBox(width: 8),
            chip(
              label: source.title,
              selected:
                  _filterKind == _EventsFilterKind.source &&
                  _selectedSourceId == source.source,
              onSelected: () => setState(() {
                _filterKind = _EventsFilterKind.source;
                _selectedSourceId = source.source;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _groupedList(List<Event> events) {
    final now = DateTime.now();
    final sections = <String, ({String label, List<Event> items})>{};
    for (final event in events) {
      final key = eventSectionSortKey(event, now);
      final label = formatEventSectionLabel(event, now, context);
      final bucket = sections.putIfAbsent(
        key,
        () => (label: label, items: <Event>[]),
      );
      bucket.items.add(event);
    }
    final orderedKeys = sections.keys.toList()..sort();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900 ? 2 : 1;
            final cardHeight = EventCompactCardView.heightFor(context);
            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  for (final key in orderedKeys) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          sections[key]!.label,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: columns == 1
                          ? SliverList.separated(
                              itemCount: sections[key]!.items.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) => SizedBox(
                                height: math.max(cardHeight, 84),
                                child: EventCompactCardView(
                                  event: sections[key]!.items[index],
                                ),
                              ),
                            )
                          : SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisSpacing: 10,
                                    crossAxisSpacing: 12,
                                    mainAxisExtent: math.max(cardHeight, 88),
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) => EventCompactCardView(
                                  event: sections[key]!.items[index],
                                ),
                                childCount: sections[key]!.items.length,
                              ),
                            ),
                    ),
                  ],
                  const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
