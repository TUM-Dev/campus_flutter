import 'dart:convert';
import 'dart:io';

import 'package:campus_flutter/base/errorHandling/error_handling_router.dart';
import 'package:campus_flutter/personComponent/model/profile/profile.dart';
import 'package:campus_flutter/personComponent/viewModel/profile_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/employee_card_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/student_card_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/views/employee_information_view.dart';
import 'package:campus_flutter/studentCardComponent/views/id_cards_view.dart';
import 'package:campus_flutter/studentCardComponent/views/bar_code_view.dart';
import 'package:campus_flutter/studentCardComponent/views/information_view.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The shipped translations, so a missing key shows up here.
class _Translations extends AssetLoader {
  const _Translations(this.language);
  final String language;

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('assets/translations/$language.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _Students extends StudentCardViewModel {
  _Students(this.result);
  final Object result;

  @override
  Future fetch(bool forcedRefresh) async {
    if (result case final List<StudentCard> cards) {
      studentCard.add(cards);
    } else {
      studentCard.addError(result);
    }
  }
}

class _Employees extends EmployeeCardViewModel {
  _Employees(this.result, {this.age = Duration.zero});
  final Object result;
  final Duration age;
  int forcedRefreshes = 0;

  @override
  Future<void> fetch(bool forcedRefresh) async {
    if (forcedRefresh) forcedRefreshes++;
    if (result case final List<EmployeeCard> cards) {
      lastFetched.add(DateTime.now().subtract(age));
      employeeCard.add(cards);
    } else {
      employeeCard.addError(result);
    }
  }
}

/// Without an ID the profile could not be loaded, unless it is still [pending].
class _Profiles extends ProfileViewModel {
  _Profiles(String? obfuscatedId, {bool pending = false}) {
    if (obfuscatedId != null) {
      load(obfuscatedId);
    } else if (!pending) {
      profile.addError(Exception('offline'));
    }
  }

  void load(String obfuscatedId) =>
      profile.add(Profile(obfuscatedID: obfuscatedId));

  @override
  Future<void> fetch(bool forcedRefresh) async {}
}

// A 1x1 PNG.
const _photo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

EmployeeCard _staff({
  EmployeeCardStatus status = EmployeeCardStatus.ok,
  DateTime? validUntil,
}) => EmployeeCard(
  status: status,
  name: 'Erika Musterfrau',
  tumId: 'ab12cde',
  organisations: ['Lehrstuhl für Beispieltechnik'],
  validUntil: validUntil,
  libraryCode: 'ab12cde@mytum.de',
  image: _photo,
);

StudentCard _student() => StudentCard(
  id: 'S*1',
  name: 'Erika Studentin',
  birthday: DateTime(2000),
  studyID: '00000000',
  chipID: '0000',
  semester: '26W',
  validFrom: DateTime(2000),
  validUntil: DateTime(2099),
  studies: [],
  libraryID: 'ab12cde@mytum.de',
  image: _photo,
);

Future<void> _pump(
  WidgetTester tester, {
  required _Students students,
  required _Employees employees,
  String language = 'de',
  Size size = const Size(390, 844),
  double textScale = 1,
  String? personId,
  _Profiles? profiles,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await EasyLocalization.ensureInitialized();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        studentCardViewModel.overrideWithValue(students),
        employeeCardViewModel.overrideWithValue(employees),
        profileViewModel.overrideWith((ref) => profiles ?? _Profiles(personId)),
      ],
      child: EasyLocalization(
        supportedLocales: [Locale(language)],
        startLocale: Locale(language),
        saveLocale: false,
        path: 'unused',
        assetLoader: _Translations(language),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: [
              ...GlobalMaterialLocalizations.delegates,
              ...context.localizationDelegates,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: const Scaffold(body: IdCardsView()),
          ),
        ),
      ),
    ),
  );
  // The validity badge animates forever, so pumpAndSettle would not return.
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Removes the sheet, which cancels the timers of the card.
Future<void> dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
}

void main() {
  testWidgets('staff only: the card without a switch', (tester) async {
    await _pump(
      tester,
      students: _Students(<StudentCard>[]),
      employees: _Employees([_staff()]),
    );

    expect(find.byType(EmployeeInformationView), findsOneWidget);
    expect(find.text('Beschäftigtenausweis'), findsOneWidget);
    expect(find.text('Gültig für die Dauer der Beschäftigung'), findsOneWidget);
    expect(find.text('VALID'), findsOneWidget);
    expect(find.text('Studium'), findsNothing);
    await dispose(tester);
  });

  testWidgets('fixed term shows the end date', (tester) async {
    await _pump(
      tester,
      students: _Students(<StudentCard>[]),
      employees: _Employees([
        _staff(validUntil: DateTime(2099, 8, 31, 23, 59)),
      ]),
    );

    expect(find.text('Gültig bis: 31.08.2099'), findsOneWidget);
    await dispose(tester);
  });

  testWidgets('both cards: study card first, then switch', (tester) async {
    await _pump(
      tester,
      students: _Students([_student()]),
      employees: _Employees([_staff()]),
    );

    expect(find.byType(InformationView), findsOneWidget);
    expect(find.byType(BarCodeView), findsOneWidget);
    expect(find.byType(EmployeeInformationView), findsNothing);

    await tester.tap(find.text('Beschäftigung'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(EmployeeInformationView), findsOneWidget);
    expect(find.byType(InformationView), findsNothing);
    await dispose(tester);
  });

  testWidgets('students see no trace of a failing staff lookup', (
    tester,
  ) async {
    await _pump(
      tester,
      students: _Students([_student()]),
      employees: _Employees(Exception('not deployed')),
    );

    expect(find.byType(InformationView), findsOneWidget);
    expect(find.text('Beschäftigung'), findsNothing);
    await dispose(tester);
  });

  testWidgets('no photo: no card, but a way to check again', (tester) async {
    final employees = _Employees([_staff(status: EmployeeCardStatus.noPhoto)]);
    await _pump(
      tester,
      students: _Students(<StudentCard>[]),
      employees: employees,
    );

    expect(find.byType(EmployeeInformationView), findsNothing);
    expect(find.text('Beschäftigtenausweis nicht verfügbar'), findsOneWidget);

    await tester.tap(find.text('Erneut prüfen'));
    expect(employees.forcedRefreshes, 1);
    await dispose(tester);
  });

  testWidgets('a card older than seven days is hidden', (tester) async {
    await _pump(
      tester,
      students: _Students(<StudentCard>[]),
      employees: _Employees([_staff()], age: const Duration(days: 8)),
    );

    expect(find.byType(EmployeeInformationView), findsNothing);
    expect(find.text('Ausweis nicht aktuell'), findsOneWidget);
    expect(find.text('VALID'), findsNothing);
    await dispose(tester);
  });

  testWidgets('neither card', (tester) async {
    await _pump(
      tester,
      students: _Students(<StudentCard>[]),
      employees: _Employees(<EmployeeCard>[]),
    );

    expect(find.text('Kein Ausweis verfügbar'), findsOneWidget);
    await dispose(tester);
  });

  for (final (personId, who) in [
    ('5*A', 'a student'),
    ('6*A', 'an external person'),
  ]) {
    testWidgets('no student card and a failing staff lookup: $who', (
      tester,
    ) async {
      await _pump(
        tester,
        students: _Students(<StudentCard>[]),
        employees: _Employees(Exception('not deployed')),
        personId: personId,
      );

      expect(find.byType(ErrorHandlingRouter), findsNothing);
      expect(
        find.text('Kein Ausweis verfügbar'),
        personId == '5*A' ? findsNothing : findsOneWidget,
      );
      await dispose(tester);
    });
  }

  for (final (personId, who) in [
    ('3*A', 'staff'),
    (null, 'somebody without a profile'),
  ]) {
    testWidgets('$who see why the card could not be loaded', (tester) async {
      await _pump(
        tester,
        students: _Students(<StudentCard>[]),
        employees: _Employees(Exception('offline')),
        personId: personId,
      );

      expect(find.byType(ErrorHandlingRouter), findsOneWidget);
      await dispose(tester);
    });
  }

  testWidgets('waits for the profile before deciding who is asking', (
    tester,
  ) async {
    final profiles = _Profiles(null, pending: true);
    await _pump(
      tester,
      students: _Students(<StudentCard>[]),
      employees: _Employees(Exception('not deployed')),
      profiles: profiles,
    );

    expect(find.byType(ErrorHandlingRouter), findsNothing);
    expect(find.text('Kein Ausweis verfügbar'), findsNothing);

    profiles.load('5*A');
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.byType(ErrorHandlingRouter), findsNothing);
    expect(find.textContaining('Studierendenausweis'), findsOneWidget);
    await dispose(tester);
  });

  testWidgets('a failed study card does not hide the staff card', (
    tester,
  ) async {
    await _pump(
      tester,
      students: _Students(Exception('offline')),
      employees: _Employees([_staff()]),
    );

    expect(find.byType(EmployeeInformationView), findsOneWidget);
    expect(find.byType(ErrorHandlingRouter), findsNothing);

    await tester.tap(find.text('Studium'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ErrorHandlingRouter), findsOneWidget);
    await dispose(tester);
  });

  for (final language in ['de', 'en']) {
    testWidgets('fits a small phone with large text ($language)', (
      tester,
    ) async {
      await _pump(
        tester,
        students: _Students([_student()]),
        employees: _Employees([_staff()]),
        language: language,
        size: const Size(320, 568),
        textScale: 1.5,
      );
      await tester.tap(
        find.text(language == 'de' ? 'Beschäftigung' : 'Employment'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(EmployeeInformationView), findsOneWidget);
      expect(tester.takeException(), isNull);
      await dispose(tester);
    });
  }
}
