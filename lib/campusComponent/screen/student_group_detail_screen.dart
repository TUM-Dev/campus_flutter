import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/util/seperated_list.dart';
import 'package:campus_flutter/base/util/string_parser.dart';
import 'package:campus_flutter/base/util/url_launcher.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/service/news_service.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/campusComponent/view/event/event_compact_card_view.dart';
import 'package:campus_flutter/campusComponent/view/news/news_links.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
import 'package:campus_flutter/campusComponent/viewmodel/events_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/news_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class StudentGroupDetailScreen extends ConsumerStatefulWidget {
  const StudentGroupDetailScreen({super.key, required this.group});

  final StudentGroup group;

  @override
  ConsumerState<StudentGroupDetailScreen> createState() =>
      _StudentGroupDetailScreenState();
}

class _StudentGroupDetailScreenState
    extends ConsumerState<StudentGroupDetailScreen> {
  Future<List<Event>>? _clubEventsFuture;
  List<News>? _fallbackNews;
  bool _loadingFallbackNews = false;
  Language? _loadedLanguage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = campusLanguageForContext(context);
    if (_loadedLanguage != language) {
      _loadedLanguage = language;
      _loadRelated(language, forceRefresh: false);
    }
  }

  void _loadRelated(Language language, {required bool forceRefresh}) {
    final group = widget.group;
    if (group.hasClubId) {
      _clubEventsFuture = ref
          .read(eventsViewModel)
          .fetchClubEvents(group.clubId!, language: language);
    }
    if (group.linkedSourceIds.isNotEmpty) {
      ref.read(newsViewModel).fetch(forceRefresh, language: language).then((_) {
        if (mounted) _loadFallbackNewsIfNeeded(language);
      });
    }
  }

  Future<void> _loadFallbackNewsIfNeeded(Language language) async {
    final newsVM = ref.read(newsViewModel);
    final newsSources = newsVM.newsCapableSourcesFor(
      widget.group.linkedSourceIds,
    );
    if (newsSources.isEmpty) return;
    final ids = newsSources.map((s) => s.source).toSet();
    final cached = newsVM.cachedNewsForSources(ids);
    if (cached.isNotEmpty || _loadingFallbackNews) return;
    setState(() => _loadingFallbackNews = true);
    try {
      final fetched = <News>[];
      for (final source in newsSources) {
        final numericId = int.tryParse(source.source);
        if (numericId == null || numericId <= 0) continue;
        final result = await NewsService.fetchNewsForSource(
          numericId,
          language: language,
        );
        fetched.addAll(result.$2);
      }
      fetched.sort(
        (a, b) => b.date.toDateTime().compareTo(a.date.toDateTime()),
      );
      if (mounted) setState(() => _fallbackNews = fetched);
    } catch (_) {
      // Keep the empty/cached state cleanly on fallback failure.
    } finally {
      if (mounted) setState(() => _loadingFallbackNews = false);
    }
  }

  Future<void> _refresh() async {
    final language = campusLanguageForContext(context);
    setState(() {
      _fallbackNews = null;
      _loadRelated(language, forceRefresh: true);
    });
    if (_clubEventsFuture != null) {
      await _clubEventsFuture;
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final description = group.parsedDescription;
    final linkUrl = group.linkUrl.trim();
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(group.parsedName)),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 160,
                          child: StudentGroupLogo(
                            coverUrl: group.coverUrl,
                            padding: const EdgeInsets.all(20),
                            iconSize: 48,
                          ),
                        ),
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group.parsedName,
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Chip(
                                    label: Text(
                                      context.tr(
                                        group.kind == StudentGroupKind.council
                                            ? 'studentCouncil'
                                            : 'studentClubs',
                                      ),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    color: WidgetStatePropertyAll(
                                      colors.primary.withValues(alpha: 0.12),
                                    ),
                                    side: BorderSide.none,
                                    labelStyle: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(color: colors.primary),
                                  ),
                                  for (final title in group.collectionTitles)
                                    Chip(
                                      label: Text(title),
                                      visualDensity: VisualDensity.compact,
                                      color: WidgetStatePropertyAll(
                                        colors.surface,
                                      ),
                                      side: BorderSide(
                                        color: colors.outlineVariant,
                                      ),
                                      labelStyle: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(color: colors.onSurface),
                                    ),
                                ],
                              ),
                              if (description.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                SelectableLinkify(
                                  text: description,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                  onOpen: (link) =>
                                      UrlLauncher.urlString(link.url, ref),
                                ),
                              ],
                              if (linkUrl.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: () =>
                                      UrlLauncher.urlString(linkUrl, ref),
                                  icon: const Icon(Icons.open_in_new),
                                  label: Text(context.tr('visitWebsite')),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (group.hasClubId) ...[
                    const SizedBox(height: 24),
                    Text(
                      context.tr('upcomingEvents'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    _upcomingEventsSection(),
                  ],
                  if (group.linkedSourceIds.isNotEmpty) _newsSection(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _upcomingEventsSection() {
    return FutureBuilder<List<Event>>(
      future: _clubEventsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(context.tr('noUpcomingEventsForGroup')),
            ),
          );
        }
        final events = snapshot.data ?? const <Event>[];
        if (events.isEmpty) {
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(context.tr('noUpcomingEventsForGroup')),
            ),
          );
        }
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: SeparatedList.widgets(
            widgets: [
              for (final event in events)
                ListTile(
                  leading: EventDateBadge(event: event, width: 44, height: 48),
                  title: Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    formatEventDateTimeRange(event, context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(eventDetails, extra: event),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _newsSection() {
    final newsVM = ref.watch(newsViewModel);
    return StreamBuilder<List<NewsSource>?>(
      stream: newsVM.sources,
      builder: (context, _) {
        final newsSources = newsVM.newsCapableSourcesFor(
          widget.group.linkedSourceIds,
        );
        if (newsSources.isEmpty) return const SizedBox.shrink();
        final ids = newsSources.map((s) => s.source).toSet();
        return StreamBuilder<List<News>?>(
          stream: newsVM.news,
          builder: (context, _) {
            final cached = newsVM.cachedNewsForSources(ids);
            final articles = (cached.isNotEmpty ? cached : (_fallbackNews ?? const <News>[]))
                .take(5)
                .toList(growable: false);
            if (articles.isEmpty && !_loadingFallbackNews) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                OverflowBar(
                  alignment: MainAxisAlignment.spaceBetween,
                  overflowAlignment: OverflowBarAlignment.start,
                  children: [
                    Text(
                      context.tr('latestNews'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton(
                      onPressed: () =>
                          context.push(news, extra: newsSources.first.source),
                      child: Text(context.tr('seeAllInNews')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (articles.isEmpty)
                  const Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: SeparatedList.widgets(
                      widgets: [
                        for (final item in articles)
                          ListTile(
                            title: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${item.sourceTitle} · ${StringParser.dateFormatter(item.date.toDateTime(), context)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.open_in_new, size: 18),
                            onTap: item.openAction(ref),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
