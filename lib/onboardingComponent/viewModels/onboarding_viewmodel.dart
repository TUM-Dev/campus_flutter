import 'dart:developer';

import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_config.dart';
import 'package:campus_flutter/base/enums/credentials.dart';
import 'package:campus_flutter/base/networking/protocols/api.dart';
import 'package:campus_flutter/base/networking/base/rest_client.dart';
import 'package:campus_flutter/base/routing/router_service.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/providers/default_campus_provider.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_preference_service.dart';
import 'package:campus_flutter/calendarComponent/viewModels/calendar_viewmodel.dart';
import 'package:campus_flutter/campusComponent/viewmodel/movies_viewmodel.dart';
import 'package:campus_flutter/homeComponent/viewmodel/departures_viewmodel.dart';
import 'package:campus_flutter/onboardingComponent/model/confirm.dart';
import 'package:campus_flutter/onboardingComponent/model/tum_id.dart';
import 'package:campus_flutter/onboardingComponent/services/onboarding_service.dart';
import 'package:campus_flutter/main.dart';
import 'package:campus_flutter/personComponent/viewModel/person_details_viewmodel.dart';
import 'package:campus_flutter/personComponent/viewModel/profile_viewmodel.dart';
import 'package:campus_flutter/placesComponent/viewModels/cafeterias_viewmodel.dart';
import 'package:campus_flutter/placesComponent/viewModels/study_rooms_viewmodel.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
import 'package:campus_flutter/settingsComponent/viewModels/settings_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/student_card_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:rxdart/rxdart.dart';

final onboardingViewModel = Provider((ref) => OnboardingViewModel());

class OnboardingViewModel {
  final _storage = const FlutterSecureStorage();
  BehaviorSubject<Credentials?> credentials = BehaviorSubject.seeded(null);
  BehaviorSubject<bool> tumIdValid = BehaviorSubject.seeded(false);

  final TextEditingController tumIdController = TextEditingController();

  String get tumId => TumId.normalize(tumIdController.text);

  void clearTextFields() {
    tumIdController.clear();
    tumIdValid.add(false);
  }

  void checkTumId(BuildContext context) {
    if (tumId.isEmpty) {
      tumIdValid.add(false);
      return;
    }

    final error = TumId.validationError(tumId);
    if (error != null) {
      tumIdValid.addError(context.tr(error));
      return;
    }

    tumIdValid.add(true);
  }

  Future<bool> checkLogin() async {
    return _storage
        .read(key: TumOnlineConfig.tokenKey)
        .then(
          (value) async {
            final status = getIt<OnboardingService>().getOnboardingStatus();
            if (value != null) {
              Api.tumToken = value;
              credentials.add(Credentials.tumId);
              return true;
            } else if (status != null && status) {
              credentials.add(Credentials.noTumId);
              return true;
            } else {
              credentials.add(Credentials.none);
              return false;
            }
          },
          onError: (error) {
            log(error.toString());
            credentials.add(Credentials.none);
            return false;
          },
        );
  }

  Future<void> requestLogin() async {
    if (TumId.validationError(tumId) != null) {
      throw ArgumentError('Invalid TUM ID');
    }
    final token = await OnboardingService.requestNewToken(true, tumId);
    // Keep pending access in memory until the user activates it in TUMonline.
    Api.tumToken = token.content;
  }

  Future<Confirm> confirmLogin() async {
    return OnboardingService.confirmToken(true).then((value) async {
      if (value.confirmed) {
        await _storage.write(
          key: TumOnlineConfig.tokenKey,
          value: Api.tumToken,
        );
        credentials.add(Credentials.tumId);
      }
      return value;
    });
  }

  void skip(BuildContext context) {
    context.push(locationPermission);
  }

  void finishOnboarding(WidgetRef ref, BuildContext context) {
    getIt<OnboardingService>().setOnboarded();
    getIt<RouterService>().setOnboarded();
    ref.read(studentCardViewModel).fetch(false);
    context.go(home);
  }

  Future resetPreferences(WidgetRef ref) async {
    getIt<UserPreferencesService>().resetAll();
    ref.invalidate(defaultCampusProvider);
    ref.invalidate(departureViewModel);
    ref.invalidate(cafeteriasViewModel);
    ref.invalidate(studyRoomsViewModel);
    ref.invalidate(movieViewModel);
    getIt<CalendarPreferenceService>().resetPreferences();
    ref.read(settingsViewModel).loadPreferences();
    ref.read(calendarViewModel).resetPreferences();
  }

  Future logout(WidgetRef ref) async {
    // Prevent newly started requests from using the old token during cleanup.
    Api.tumToken = "";
    ref.invalidate(profileViewModel);
    ref.invalidate(personDetailsViewModel);
    ref.invalidate(studentCardViewModel);
    await getIt<RestClient>().clearCache();
    await _storage.delete(key: TumOnlineConfig.tokenKey);
    credentials.add(Credentials.none);
    await resetPreferences(ref);

    if (TumOnlineConfig.isQuality) return;

    try {
      await HomeWidget.saveWidgetData("calendar", null);
      await HomeWidget.saveWidgetData("calendar_save", null);
      await HomeWidget.updateWidget(
        iOSName: "CalendarWidget",
        androidName: "widgets.calendar.CalendarWidgetProvider",
      );
    } on PlatformException catch (error, stack) {
      // A launcher widget failure must not interrupt signing out of the app.
      log(
        "Failed to clear the calendar widget on logout",
        error: error,
        stackTrace: stack,
      );
    }
  }
}
