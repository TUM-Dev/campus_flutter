import 'package:campus_flutter/base/enums/search_category.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
import 'package:campus_flutter/searchComponent/viewModels/search_viewmodel.dart';
import 'package:campus_flutter/searchComponent/viewModels/searchableViewModels/student_club_search_viewmodel.dart';
import 'package:campus_flutter/searchComponent/views/search_result_card_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class StudentClubSearchResultView extends ConsumerWidget {
  const StudentClubSearchResultView({super.key, required this.searchVM});

  final Provider<SearchViewModel> searchVM;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SearchResultCardView<StudentClubSearchViewModel, StudentClubSearch>(
      searchCategory: SearchCategory.studentClub,
      searchVM: searchVM,
      searchCategoryVM: studentClubSearchViewModel,
      body: (studentClubSearch) {
        final group = studentClubSearch.group;
        return ListTile(
          leading: SizedBox(
            width: 56,
            height: 44,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: StudentGroupLogo(coverUrl: group.coverUrl),
            ),
          ),
          title: Text(group.parsedName),
          subtitle: group.collectionTitles.isNotEmpty
              ? Text(
                  group.collectionTitles.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
          onTap: () => context.push(studentGroup, extra: group),
        );
      },
    );
  }
}
