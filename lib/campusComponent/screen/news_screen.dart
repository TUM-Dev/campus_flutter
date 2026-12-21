import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/view/news/news_card_view.dart';
import 'package:campus_flutter/campusComponent/view/shared/campus_collection_view.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
import 'package:campus_flutter/campusComponent/viewmodel/news_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/student_club_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key, this.initialSourceId});

  final String? initialSourceId;

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  Locale? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = context.locale;
    if (_locale != locale) {
      _locale = locale;
      final language = campusLanguageForLocale(locale);
      ref.read(newsViewModel).fetch(false, language: language);
      ref
          .read(studentClubViewModel)
          .fetchStudentGroups(false, language: language);
    }
  }

  Future<void> _refresh() async {
    final language = campusLanguageForContext(context);
    await ref.read(newsViewModel).fetch(true, language: language);
  }

  @override
  Widget build(BuildContext context) {
    final newsVM = ref.watch(newsViewModel);
    final clubVM = ref.watch(studentClubViewModel);

    return StreamBuilder<Map<String, List<News>>?>(
      stream: newsVM.newsBySource,
      builder: (context, snapshot) {
        final sources = snapshot.data?.entries.toList() ?? const [];
        final initialIndex = widget.initialSourceId == null
            ? 0
            : sources
                  .indexWhere((entry) => entry.key == widget.initialSourceId)
                  .clamp(0, sources.isEmpty ? 0 : sources.length - 1);

        String tabTitle(MapEntry<String, List<News>> entry) {
          final sourceMeta = newsVM.sourceById(entry.key);
          if (sourceMeta != null && sourceMeta.title.trim().isNotEmpty) {
            return sourceMeta.title;
          }
          return entry.value.firstOrNull?.sourceTitle ?? entry.key;
        }

        Widget collection(int? index) {
          final entry = index == null ? null : sources[index];
          final items = entry?.value;
          final sourceMeta = entry == null ? null : newsVM.sourceById(entry.key);

          final grid = CampusCollectionView(
            label: context.tr('news'),
            icon: Icons.newspaper_outlined,
            storageKey: entry == null ? 'news-empty' : 'news-${entry.key}',
            onRefresh: _refresh,
            hasData: snapshot.hasData,
            error: snapshot.error,
            stackTrace: snapshot.stackTrace,
            itemCount: items?.length ?? 0,
            minimumCardWidth: 300,
            cardAspectRatio: 1.1,
            itemBuilder: (context, idx) =>
                NewsCardView(news: items![idx], width: 0),
          );

          if (sourceMeta == null || !sourceMeta.hasClubId()) {
            return grid;
          }

          return StreamBuilder<List<StudentGroupCollection>?>(
            stream: clubVM.clubCollections,
            builder: (context, _) {
              final linkedGroup = clubVM.groupForClubId(sourceMeta.clubId);
              if (linkedGroup == null) return grid;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            dense: true,
                            leading: SizedBox(
                              width: 36,
                              height: 36,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: StudentGroupLogo(
                                  coverUrl: linkedGroup.coverUrl,
                                  padding: const EdgeInsets.all(4),
                                  iconSize: 20,
                                ),
                              ),
                            ),
                            title: Text(linkedGroup.parsedName),
                            subtitle: Text(context.tr('viewGroupAndEvents')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.push(studentGroup, extra: linkedGroup),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: grid),
                ],
              );
            },
          );
        }

        return DefaultTabController(
          key: ValueKey('news-${sources.length}-${widget.initialSourceId}'),
          initialIndex: sources.isEmpty ? 0 : initialIndex,
          length: sources.isEmpty ? 1 : sources.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(context.tr('news')),
              actions: [
                IconButton(
                  onPressed: _refresh,
                  tooltip: context.tr('refresh'),
                  icon: const Icon(Icons.refresh),
                ),
              ],
              bottom: sources.isEmpty
                  ? null
                  : TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [for (final source in sources) Tab(text: tabTitle(source))],
                    ),
            ),
            body: sources.isEmpty
                ? collection(null)
                : TabBarView(
                    children: [
                      for (var index = 0; index < sources.length; index++)
                        collection(index),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
