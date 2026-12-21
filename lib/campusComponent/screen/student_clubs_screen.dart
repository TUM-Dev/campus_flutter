import 'package:campus_flutter/base/util/url_launcher.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/view/shared/campus_collection_view.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
import 'package:campus_flutter/campusComponent/viewmodel/student_club_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

typedef StudentClubsScreen = StudentGroupsScreen;

class StudentGroupsScreen extends ConsumerStatefulWidget {
  const StudentGroupsScreen({super.key});

  @override
  ConsumerState<StudentGroupsScreen> createState() =>
      _StudentGroupsScreenState();
}

class _StudentGroupsScreenState extends ConsumerState<StudentGroupsScreen> {
  Locale? _locale;
  StudentGroupKind _kind = StudentGroupKind.club;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = context.locale;
    final model = ref.read(studentClubViewModel);
    if ((_locale != null && _locale != locale) ||
        (_locale == null &&
            model.clubCollections.value == null &&
            !model.clubCollections.hasError)) {
      model.fetchStudentClubs(false, context);
    }
    _locale = locale;
  }

  Future<void> _refresh() async =>
      await ref.read(studentClubViewModel).fetchStudentClubs(true, context);

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(studentClubViewModel);
    final stream = _kind == StudentGroupKind.club
        ? vm.clubCollections
        : vm.councilCollections;
    final label = _kind == StudentGroupKind.club
        ? context.tr('studentClubs')
        : context.tr('studentCouncils');

    return StreamBuilder<List<StudentGroupCollection>?>(
      stream: stream,
      builder: (context, snapshot) {
        final collections = snapshot.data ?? const <StudentGroupCollection>[];
        Widget collection(int? index) {
          final items = index == null ? null : collections[index].groups;
          return CampusCollectionView(
            label: label,
            icon: Icons.groups_outlined,
            storageKey: index == null
                ? 'groups-${_kind.name}-empty'
                : 'groups-${_kind.name}-${collections[index].parsedTitle}',
            onRefresh: _refresh,
            hasData: snapshot.hasData,
            error: snapshot.error,
            stackTrace: snapshot.stackTrace,
            itemCount: items?.length ?? 0,
            minimumCardWidth: 160,
            cardAspectRatio: 1,
            cardHeight: StudentClubCardView.heightFor(context),
            itemBuilder: (context, idx) =>
                StudentClubCardView(group: items![idx]),
          );
        }

        return DefaultTabController(
          key: ValueKey('${_kind.name}-${collections.length}'),
          length: collections.isEmpty ? 1 : collections.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(context.tr('studentGroups')),
              actions: [
                IconButton(
                  onPressed: _refresh,
                  tooltip: context.tr('refresh'),
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  onPressed: () => UrlLauncher.urlString(
                    context.locale.languageCode == 'de'
                        ? 'https://www.sv.tum.de/sv/hochschulgruppen/'
                        : 'https://www.sv.tum.de/en/sv/student-groups/',
                    ref,
                  ),
                  tooltip: context.tr('openWebsite'),
                  icon: const Icon(Icons.open_in_new),
                ),
              ],
              bottom: collections.isEmpty
                  ? null
                  : TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [
                        for (final col in collections)
                          Tab(text: col.parsedTitle),
                      ],
                    ),
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<StudentGroupKind>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: StudentGroupKind.club,
                          label: Text(
                            context.tr('studentClubs'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment(
                          value: StudentGroupKind.council,
                          label: Text(
                            context.tr('studentCouncils'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {_kind},
                      onSelectionChanged: (selection) => setState(() {
                        _kind = selection.first;
                      }),
                    ),
                  ),
                ),
                Expanded(
                  child: collections.isEmpty
                      ? collection(null)
                      : TabBarView(
                          children: [
                            for (var index = 0; index < collections.length; index++)
                              collection(index),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
