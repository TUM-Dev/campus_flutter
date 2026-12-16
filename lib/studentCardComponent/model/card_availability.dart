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

  /// TUMonline's person group "3", or not known because the profile could not
  /// be loaded. Only then is a failing staff lookup shown as an error. Known
  /// students and external users keep what the app showed before.
  required bool mayBeStaff,
}) {
  final student = hasStudentCard == true && !studentFailed;
  final employee = hasEmployeeCard == true && !employeeFailed;

  if (student && employee) return CardsLayout.both;
  if (student) return CardsLayout.student;
  if (employee) {
    if (studentFailed) return CardsLayout.both;
    // Somebody with both cards must not see the staff card first and then jump
    // to the study tab.
    return hasStudentCard == null ? CardsLayout.loading : CardsLayout.employee;
  }
  if ((hasStudentCard == null && !studentFailed) ||
      (hasEmployeeCard == null && !employeeFailed)) {
    return CardsLayout.loading;
  }
  if (studentFailed) return CardsLayout.studentError;
  if (employeeFailed && mayBeStaff) return CardsLayout.employeeError;
  return CardsLayout.none;
}
