import 'package:campus_flutter/studentCardComponent/model/card_availability.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:flutter_test/flutter_test.dart';

CardsLayout layout({
  bool? student = false,
  bool studentFailed = false,
  bool? employee = false,
  bool employeeFailed = false,
  bool mayBeStaff = false,
}) => resolveCardsLayout(
  hasStudentCard: student,
  studentFailed: studentFailed,
  hasEmployeeCard: employee,
  employeeFailed: employeeFailed,
  mayBeStaff: mayBeStaff,
);

void main() {
  group('which parts of the sheet are shown', () {
    test('one card or both', () {
      expect(layout(student: true), CardsLayout.student);
      expect(layout(employee: true), CardsLayout.employee);
      expect(layout(student: true, employee: true), CardsLayout.both);
    });

    test('a student card is shown while the staff card still loads', () {
      expect(layout(student: true, employee: null), CardsLayout.student);
    });

    test('waits while nothing is known', () {
      expect(layout(student: null, employee: null), CardsLayout.loading);
      expect(layout(employee: null), CardsLayout.loading);
      expect(layout(student: null), CardsLayout.loading);
    });

    test('the staff card waits for the study card', () {
      expect(layout(student: null, employee: true), CardsLayout.loading);
    });

    test('a failing staff lookup does not disturb students', () {
      expect(
        layout(student: true, employee: null, employeeFailed: true),
        CardsLayout.student,
      );
      // Not staff, so no new error screen.
      expect(layout(employee: null, employeeFailed: true), CardsLayout.none);
    });

    test('errors are shown when there is no card to show instead', () {
      expect(
        layout(employee: null, employeeFailed: true, mayBeStaff: true),
        CardsLayout.employeeError,
      );
      expect(
        layout(student: null, studentFailed: true),
        CardsLayout.studentError,
      );
    });

    test('a failed student card keeps its tab next to a staff card', () {
      expect(
        layout(student: null, studentFailed: true, employee: true),
        CardsLayout.both,
      );
    });

    test('neither card', () {
      expect(layout(), CardsLayout.none);
    });
  });

  group('age of the staff card', () {
    final now = DateTime(2026, 12, 11, 12);

    test('is shown for seven days', () {
      expect(isEmployeeCardStale(now, now), isFalse);
      expect(
        isEmployeeCardStale(now.subtract(const Duration(days: 7)), now),
        isFalse,
      );
      expect(
        isEmployeeCardStale(
          now.subtract(const Duration(days: 7, seconds: 1)),
          now,
        ),
        isTrue,
      );
    });

    test('is hidden if the age is unknown or the clock was turned back', () {
      expect(isEmployeeCardStale(null, now), isTrue);
      expect(
        isEmployeeCardStale(now.add(const Duration(days: 1)), now),
        isTrue,
      );
    });
  });

  test('cards with an unknown status are not shown', () {
    expect(visibleEmployeeCard(null), isNull);
    expect(visibleEmployeeCard([]), isNull);
    expect(
      visibleEmployeeCard([EmployeeCard(status: EmployeeCardStatus.unknown)]),
      isNull,
    );
    expect(
      visibleEmployeeCard([EmployeeCard(status: EmployeeCardStatus.noPhoto)]),
      isNotNull,
    );
  });
}
