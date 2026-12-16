import 'dart:convert';
import 'dart:io';

import 'package:campus_flutter/homeComponent/view/contactCard/contact_card_view.dart';
import 'package:campus_flutter/personComponent/model/profile/profile.dart';
import 'package:campus_flutter/personComponent/viewModel/person_details_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/employee_card_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/student_card_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('assets/translations/de.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _Details extends PersonDetailsViewModel {
  _Details() : super(null);

  @override
  Future fetch(bool forcedRefresh) async =>
      personDetails.addError(Exception('offline'));
}

// A 1x1 PNG.
const _photo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

final _student = StudentCard(
  id: 'S*1',
  name: 'Erika Studentin',
  birthday: DateTime(2000),
  studyID: '00000000',
  chipID: '0000',
  semester: '26W',
  validFrom: DateTime(2000),
  validUntil: DateTime(2099),
  studies: [],
  image: _photo,
);

final _staff = EmployeeCard(
  status: EmployeeCardStatus.ok,
  name: 'Erika Musterfrau',
  image: _photo,
);

Future<EmployeeCardViewModel> pump(
  WidgetTester tester, {
  List<StudentCard> students = const [],
  List<EmployeeCard> employees = const [],
  Duration age = Duration.zero,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await EasyLocalization.ensureInitialized();
  final studentModel = StudentCardViewModel()..studentCard.add(students);
  final employeeModel = EmployeeCardViewModel()
    ..lastFetched.add(DateTime.now().subtract(age))
    ..employeeCard.add(employees);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        profileDetailsViewModel.overrideWithValue(_Details()),
        studentCardViewModel.overrideWithValue(studentModel),
        employeeCardViewModel.overrideWithValue(employeeModel),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('de')],
        startLocale: const Locale('de'),
        saveLocale: false,
        path: 'unused',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: [
              ...GlobalMaterialLocalizations.delegates,
              ...context.localizationDelegates,
            ],
            home: Scaffold(
              body: ContactCardView(
                profile: Profile(firstname: 'Erika', surname: 'Musterfrau'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return employeeModel;
}

ImageProvider? _portrait(WidgetTester tester) =>
    tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundImage;

void main() {
  testWidgets('names the staff card for staff', (tester) async {
    await pump(tester, employees: [_staff]);

    expect(find.text('BESCHÄFTIGTENAUSWEIS'), findsOneWidget);
    expect(_portrait(tester), isA<MemoryImage>());
  });

  testWidgets('names both cards', (tester) async {
    await pump(tester, students: [_student], employees: [_staff]);

    expect(find.text('AUSWEISE'), findsOneWidget);
  });

  testWidgets('students without a staff card see no change', (tester) async {
    await pump(tester, students: [_student]);

    expect(find.text('STUDENTCARD'), findsOneWidget);
  });

  testWidgets('the photo is rechecked when the app resumes', (tester) async {
    final model = await pump(tester, employees: [_staff]);
    expect(_portrait(tester), isA<MemoryImage>());

    // Time passes while the app is suspended; nothing else rebuilds the tile.
    model.lastFetched.add(DateTime.now().subtract(const Duration(days: 8)));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();

    expect(_portrait(tester), isA<AssetImage>());
  });

  testWidgets('an outdated staff photo is not shown', (tester) async {
    await pump(tester, employees: [_staff], age: const Duration(days: 8));

    expect(_portrait(tester), isA<AssetImage>());
  });
}
