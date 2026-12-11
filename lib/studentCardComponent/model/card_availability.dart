import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';

/// A staff card that could not be refreshed for this long is hidden, so that it
/// disappears from the phone of somebody who has left.
const employeeCardMaxAge = Duration(days: 7);

/// Whether the response fetched at [fetched] is too old to be shown.
bool isEmployeeCardStale(DateTime? fetched, DateTime now) {
  if (fetched == null) return true;
  // A fetch time in the future means the device clock was turned back.
  if (fetched.isAfter(now.add(const Duration(minutes: 5)))) return true;
  return now.difference(fetched) > employeeCardMaxAge;
}

/// The card to show a tab for, or `null` if the user has no staff card.
EmployeeCard? visibleEmployeeCard(List<EmployeeCard>? cards) {
  final card = cards?.firstOrNull;
  return card?.status == EmployeeCardStatus.unknown ? null : card;
}

enum CardsLayout {
  loading,
  student,
  employee,

  /// A switch between the study card and the staff card.
  both,
  studentError,
  employeeError,

  /// Neither card is available.
  none,
}

/// Which parts of the ID card sheet to show. `null` lists are still loading.
CardsLayout resolveCardsLayout({
  required bool? hasStudentCard,
  required bool studentFailed,
  required bool? hasEmployeeCard,
  required bool employeeFailed,

  /// TUMonline's person group "3". Only for these users is a failing staff
  /// lookup shown as an error. Everybody else, including anyone who cannot be
  /// identified, keeps what the app showed before there were staff cards.
  required bool isStaffPerson,
}) {
  final student = hasStudentCard == true && !studentFailed;
  final employee = hasEmployeeCard == true && !employeeFailed;

  if (student && employee) return CardsLayout.both;
  if (student) return CardsLayout.student;
  if (employee) {
    return studentFailed ? CardsLayout.both : CardsLayout.employee;
  }
  if ((hasStudentCard == null && !studentFailed) ||
      (hasEmployeeCard == null && !employeeFailed)) {
    return CardsLayout.loading;
  }
  if (studentFailed) return CardsLayout.studentError;
  if (employeeFailed && isStaffPerson) return CardsLayout.employeeError;
  return CardsLayout.none;
}
