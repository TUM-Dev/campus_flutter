import 'package:campus_flutter/base/extensions/base_64_decode_image_data.dart';
import 'package:campus_flutter/base/util/card_with_padding.dart';
import 'package:campus_flutter/base/util/string_parser.dart';
import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:campus_flutter/studentCardComponent/views/card_title_view.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:campus_flutter/studentCardComponent/views/student_card_validity_badge.dart';

class InformationView extends StatelessWidget {
  const InformationView({super.key, required this.studentCard});

  final StudentCard studentCard;

  @override
  Widget build(BuildContext context) {
    return CardWithPadding(
      child: Column(
        children: [
          const Padding(padding: EdgeInsets.symmetric(vertical: 5.0)),
          CardTitleView(title: context.tr("digitalStudentCard")),
          const Padding(padding: EdgeInsets.symmetric(vertical: 10.0)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _profileImage(),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 10.0)),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _name(context),
                    const Padding(padding: EdgeInsets.symmetric(vertical: 5.0)),
                    _infoEntryRow(
                      context.tr("birthday"),
                      DateFormat(
                        "dd.MM.yyyy",
                        "de",
                      ).format(studentCard.birthday),
                    ),
                    _infoEntryRow(context.tr("studyId"), studentCard.studyID),
                    _infoEntryRow(
                      "Semester",
                      StringParser.toShortSemesterName(
                        context,
                        studentCard.semester,
                      ),
                    ),
                    const Padding(padding: EdgeInsets.symmetric(vertical: 5.0)),
                    ..._currentSubjects(context),
                  ],
                ),
              ),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 5.0)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: _validUntil(context)),
              const SizedBox(width: 12),
              StudentCardValidityBadge(studentCard: studentCard),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profileImage() {
    return Expanded(
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(4.0)),
        child: Image(
          image: Image.memory(base64DecodeImageData(studentCard.image)).image,
        ),
      ),
    );
  }

  Widget _name(BuildContext context) {
    return Text(
      studentCard.name,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
    );
  }

  Widget _infoEntryRow(String title, String information) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            "$title:",
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
        Expanded(flex: 3, child: Text(information)),
      ],
    );
  }

  List<Widget> _currentSubjects(BuildContext context) {
    return [
      for (var studyProgram in studentCard.studies.sublist(
        0,
        studentCard.studies.length >= 2 ? 2 : studentCard.studies.length,
      ))
        Text(_subjectBuilder(studyProgram)),
    ];
  }

  String _subjectBuilder(Subject studyProgram) {
    return "${studyProgram.name}${studyProgram.degreeShort != null ? " (${studyProgram.degreeShort})" : ""}";
  }

  Widget _validUntil(BuildContext context) {
    return Text(
      "${context.tr("validUntil")}: ${DateFormat("dd.MM.yyyy", "de").format(studentCard.validUntil)}",
      style: Theme.of(context).textTheme.bodyLarge
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}
