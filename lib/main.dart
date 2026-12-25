import 'dart:async';

import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_config.dart';
import 'package:app_links/app_links.dart';
import 'package:campus_flutter/base/enums/appearance.dart';
import 'package:campus_flutter/base/util/status_message.dart';
import 'package:campus_flutter/base/enums/shortcut_item.dart';
import 'package:campus_flutter/base/networking/cache/cache_entry.dart';
import 'package:campus_flutter/base/util/enum_parser.dart';
import 'package:campus_flutter/base/util/intl_locale.dart';
import 'package:campus_flutter/base/networking/base/grpc_client.dart';
import 'package:campus_flutter/base/services/connection_service.dart';
import 'package:campus_flutter/base/services/remote_config_message_service.dart';
import 'package:campus_flutter/base/networking/base/rest_client.dart';
import 'package:campus_flutter/base/routing/router.dart';
import 'package:campus_flutter/base/routing/geo_link.dart';
import 'package:campus_flutter/base/routing/router_service.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/theme/dark_theme.dart';
import 'package:campus_flutter/base/theme/light_theme.dart';
import 'package:campus_flutter/base/theme/legacy_package_support.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_preference_service.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_sync_service.dart';
import 'package:campus_flutter/calendarComponent/services/calendar_view_service.dart';
import 'package:campus_flutter/onboardingComponent/services/onboarding_service.dart';
import 'package:campus_flutter/navigation_service.dart';
import 'package:campus_flutter/placesComponent/services/map_theme_service.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_logger/easy_logger.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:get_it/get_it.dart';
import 'package:home_widget/home_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

final getIt = GetIt.instance;
final customLocale = StateProvider<Locale?>((ref) => null);
final appearance = StateProvider<Appearance>((ref) => Appearance.system);
final hasStatusMessage = StateProvider<(bool, StatusMessage?)>(
  (ref) => (false, null),
);

Future<void> main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  // The plugin retains the initial link until the app subscribes after startup.
  final incomingLinks =
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? AppLinks().uriLinkStream
      : null;
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  await _initializeLocalization();
  await _initializeFirebase();
  await _initializeNetworkingClients();
  await _initializeServices();
  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('de')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: ProviderScope(
        child: CampusApp(
          launchedFromWidget: await _initializeHomeWidgets(),
          incomingLinks: incomingLinks,
        ),
      ),
    ),
  );
}

Future<void> _initializeLocalization() async {
  EasyLocalization.logger.enableLevels = [
    LevelMessages.error,
    LevelMessages.warning,
  ];
  await EasyLocalization.ensureInitialized();
}

Future<void> _initializeFirebase() async {
  await Firebase.initializeApp();
  if (!kDebugMode) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }
  try {
    final remoteConfig = FirebaseRemoteConfig.instance;
    await remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(minutes: 1),
        minimumFetchInterval: kDebugMode
            ? Duration.zero
            : const Duration(hours: 1),
      ),
    );
  } catch (_) {}
}

Future<void> _initializeNetworkingClients() async {
  final cacheDatabase = CacheDatabase();
  getIt.registerSingleton<RestClient>(RestClient(cacheDatabase));
  getIt.registerSingleton<GrpcClient>(
    await GrpcClient.createGrpcClient(cacheDatabase),
  );
}

Future<void> _initializeServices() async {
  final sharedPreferences = await SharedPreferences.getInstance();
  getIt.registerSingleton<ConnectionService>(ConnectionService());
  getIt.registerSingleton<MapThemeService>(MapThemeService());
  getIt.registerSingleton<NavigationService>(NavigationService());
  getIt.registerSingleton<CalendarViewService>(CalendarViewService());
  getIt.registerSingleton<OnboardingService>(
    OnboardingService(sharedPreferences),
  );
  getIt.registerSingleton<UserPreferencesService>(
    UserPreferencesService(sharedPreferences),
  );
  getIt.registerSingleton<CalendarPreferenceService>(
    CalendarPreferenceService(sharedPreferences),
  );
  getIt.registerSingleton<CalendarSyncService>(
    CalendarSyncService(sharedPreferences),
  );
}

Future<bool> _initializeHomeWidgets() async {
  try {
    HomeWidget.setAppGroupId("group.de.tum.tca-widget");
    return await HomeWidget.initiallyLaunchedFromHomeWidget() != null;
  } catch (_) {
    return false;
  }
}

class CampusApp extends ConsumerStatefulWidget {
  const CampusApp({
    super.key,
    required this.launchedFromWidget,
    this.incomingLinks,
  });

  final bool launchedFromWidget;
  final Stream<Uri>? incomingLinks;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _CampusAppState();
}

class _CampusAppState extends ConsumerState<CampusApp> {
  late QuickActions quickActions;
  StreamSubscription<Uri>? _geoLinkSubscription;
  RemoteConfigMessageService? _remoteConfigMessageService;

  @override
  void initState() {
    getIt.registerSingleton<RouterService>(RouterService(ref));
    firebaseCallback();
    quickActionsCallback();
    homeWidgetLaunchCallback();
    homeWidgetCallback();
    _geoLinkSubscription = widget.incomingLinks?.listen(
      _handleGeoLink,
      onError: (Object error) {
        debugPrint('Could not receive an incoming location link.');
      },
    );
    super.initState();
  }

  void _handleGeoLink(Uri uri) {
    final location = geoSearchLocation(uri);
    if (location == null || !mounted) return;

    final routerService = getIt<RouterService>();
    if (routerService.canNavigate) {
      ref.read(routerProvider).go(location);
    } else {
      routerService.alternativeRoute = location;
    }
  }

  @override
  void dispose() {
    unawaited(_geoLinkSubscription?.cancel());
    unawaited(_remoteConfigMessageService?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    syncIntlLocale(context);
    return MaterialApp.router(
      title: "TUM Campus App",
      debugShowCheckedModeBanner: false,
      theme: lightTheme(context),
      darkTheme: darkTheme(context),
      themeMode: ref.watch(appearance).themeMode,
      locale: context.locale,
      localizationsDelegates: [
        ...GlobalMaterialLocalizations.delegates,
        ...context.localizationDelegates,
      ],
      supportedLocales: context.supportedLocales,
      localeResolutionCallback: (locale, locales) {
        quickActions.setShortcutItems(<ShortcutItem>[
          for (var shortcutItemType in ActiveShortcuts.items)
            shortcutItemType.shortcutItem(locale),
        ]);
        return locale;
      },
      builder: (context, child) {
        final content = LegacyPackageSupport(
          child: child ?? const SizedBox.shrink(),
        );
        return TumOnlineConfig.isQuality
            ? Banner(
                message: 'QUALITY',
                location: BannerLocation.topEnd,
                child: content,
              )
            : content;
      },
      routerConfig: ref.watch(routerProvider),
    );
  }

  void firebaseCallback() {
    _remoteConfigMessageService = RemoteConfigMessageService(
      FirebaseRemoteConfig.instance,
      (message) {
        if (!mounted) return;
        ref.read(hasStatusMessage.notifier).state = (message != null, message);
      },
    );
    unawaited(_remoteConfigMessageService!.start());
  }

  void quickActionsCallback() {
    quickActions = const QuickActions()
      ..initialize((shortcutType) {
        final shortcutItemType = EnumParser.typeFromString(shortcutType);
        if (getIt<RouterService>().canNavigate) {
          ref.read(routerProvider).go(shortcutItemType.route);
        } else {
          getIt<RouterService>().alternativeRoute = shortcutItemType.route;
        }
      });
  }

  void homeWidgetLaunchCallback() {
    if (widget.launchedFromWidget) {
      getIt<RouterService>().alternativeRoute = calendar;
    }
  }

  void homeWidgetCallback() {
    HomeWidget.widgetClicked.listen((uri) async {
      if (uri != null) {
        if (uri.query.contains("calendar")) {
          if (getIt<RouterService>().canNavigate) {
            ref.read(routerProvider).go(calendar);
          } else {
            getIt<RouterService>().alternativeRoute = calendar;
          }
        }
      }
    });
  }
}
