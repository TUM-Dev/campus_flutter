import 'package:campus_flutter/base/util/intl_locale.dart';
import 'package:campus_flutter/base/util/places_util.dart';
import 'package:campus_flutter/placesComponent/model/cafeterias/dish.dart';
import 'package:campus_flutter/placesComponent/viewModels/cafeterias_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl_standalone.dart' show findSystemLocale;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

class _Translations extends AssetLoader {
  const _Translations();

  // Like the real files, this has no "localeName" key.
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => {
    'closedOn': 'closed {}',
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await findSystemLocale();
  });

  /// Pumps [builder] like the app does on a device using [deviceLocale].
  Future<void> pumpApp(
    WidgetTester tester,
    WidgetBuilder builder, {
    required String deviceLocale,
    Locale appLocale = const Locale('en'),
  }) async {
    final previousDefault = Intl.defaultLocale;
    final previousSystem = Intl.systemLocale;
    addTearDown(() {
      Intl.defaultLocale = previousDefault;
      Intl.systemLocale = previousSystem;
    });
    Intl.defaultLocale = null;
    Intl.systemLocale = deviceLocale;

    await tester.pumpWidget(
      EasyLocalization(
        key: UniqueKey(),
        supportedLocales: const [Locale('en'), Locale('de')],
        startLocale: appLocale,
        saveLocale: false,
        path: 'unused',
        assetLoader: const _Translations(),
        child: Builder(
          builder: (context) {
            syncIntlLocale(context);
            return MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: [
                ...GlobalMaterialLocalizations.delegates,
                ...context.localizationDelegates,
              ],
              home: Scaffold(body: Builder(builder: builder)),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final dish = Dish(
    name: 'Test',
    prices: {'students': Price(basePrice: 3.5)},
    labels: [],
    dishType: '',
  );

  // Device locales taken from the Crashlytics reports.
  for (final deviceLocale in ['wuu_Hans_DE', 'nyn_DE', 'lb_LU', 'ksh_DE', '']) {
    testWidgets('dish prices work on device locale "$deviceLocale"', (
      tester,
    ) async {
      await pumpApp(
        tester,
        (context) => Text(CafeteriasViewModel.formatPrice(dish, context)!),
        deviceLocale: deviceLocale,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('3.50'), findsOneWidget);
    });

    for (final view in [
      CalendarView.day,
      CalendarView.week,
      CalendarView.month,
    ]) {
      testWidgets('${view.name} calendar works on "$deviceLocale"', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pumpApp(
          tester,
          (context) => SfCalendar(
            view: view,
            timeSlotViewSettings: const TimeSlotViewSettings(
              timeFormat: 'HH:mm',
            ),
          ),
          deviceLocale: deviceLocale,
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }

  testWidgets('intl follows a language change in the settings', (tester) async {
    late BuildContext appContext;
    await pumpApp(tester, (context) {
      appContext = context;
      return Text(CafeteriasViewModel.formatPrice(dish, context)!);
    }, deviceLocale: 'lb_LU');
    expect(find.textContaining('3.50'), findsOneWidget);

    await appContext.setLocale(const Locale('de'));
    await tester.pumpAndSettle();
    expect(Intl.defaultLocale, 'de');
  });

  for (final (language, text) in [
    ('en', 'closed Wednesday'),
    ('de', 'closed Mittwoch'),
  ]) {
    testWidgets('closed cafeteria names the weekday in "$language"', (
      tester,
    ) async {
      await pumpApp(
        tester,
        (context) => PlacesUtil.openingHours(
          (false, null),
          DateTime(2020, 1, 1),
          context,
        )!,
        deviceLocale: 'en_US',
        appLocale: Locale(language),
      );
      expect(tester.takeException(), isNull);
      expect(find.text(text), findsOneWidget);
    });
  }
}
