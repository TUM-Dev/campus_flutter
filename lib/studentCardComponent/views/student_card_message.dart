import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

Widget studentCardMessage(BuildContext context) {
  final now = DateTime.now();

  // Sommersemester beginnt 01.04., Wintersemester beginnt 01.10.
  final startSummer = DateTime(now.year, 4, 1);
  final startWinter = DateTime(now.year, 10, 1);

  String message;
  String semesterStartDate;

  if (now.isBefore(startSummer)) {
    // Nächstes Semester ist Sommersemester
    semesterStartDate = "01.04.";
    message = context.tr(
      "studentCardUnavailableSummer",
      args: [semesterStartDate],
    );
  } else if (now.isBefore(startWinter)) {
    // Nächstes Semester ist Wintersemester
    semesterStartDate = "01.10.";
    message = context.tr(
      "studentCardUnavailableWinter",
      args: [semesterStartDate],
    );
  } else {
    // Nach 01.10., nächstes Semester ist wieder Sommersemester im nächsten Jahr
    semesterStartDate = "01.04."; // Optional: kann auch Jahr anhängen
    message = context.tr(
      "studentCardUnavailableSummer",
      args: [semesterStartDate],
    );
  }

  return Center(
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge, // larger than bodyMedium
    ),
  );
}
