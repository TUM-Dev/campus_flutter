import 'package:campus_flutter/base/extensions/context.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
import 'package:material_ui/material_ui.dart';

class StudentClubGridView extends StatelessWidget {
  const StudentClubGridView({
    super.key,
    required this.groups,
    required this.padding,
    required this.crossAxisCount,
    required this.withinScrollView,
  });

  final List<StudentGroup> groups;
  final EdgeInsets padding;
  final int crossAxisCount;
  final bool withinScrollView;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: withinScrollView,
      physics: withinScrollView ? const NeverScrollableScrollPhysics() : null,
      padding: padding,
      mainAxisSpacing: context.padding,
      crossAxisSpacing: context.padding,
      crossAxisCount: crossAxisCount,
      children: [
        for (final group in groups) StudentClubCardView(group: group),
      ],
    );
  }
}
