import 'package:campus_flutter/base/enums/home_widget.dart';
import 'package:campus_flutter/base/enums/user_preference.dart';
import 'package:campus_flutter/base/enums/widget_type.dart';
import 'package:campus_flutter/calendarComponent/views/homeWidget/calendar_widget_view.dart';
import 'package:campus_flutter/campusComponent/view/event/events_home_widget_view.dart';
import 'package:campus_flutter/homeComponent/view/departure/departures_widget_view.dart';
import 'package:campus_flutter/main.dart';
import 'package:campus_flutter/placesComponent/views/homeWidget/cafeteria_widget_view.dart';
import 'package:campus_flutter/placesComponent/views/homeWidget/study_room_widget_view.dart';
import 'package:campus_flutter/base/services/user_preferences_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

final homeViewModel = Provider((ref) => HomeViewModel(ref));

class HomeViewModel {
  late BehaviorSubject<List<HomeScreenWidget>> widgets;

  final Ref ref;

  HomeViewModel(this.ref) {
    final data =
        getIt<UserPreferencesService>().load(UserPreference.homeWidgets)
            as List<String>? ??
        <String>[];
    List<HomeScreenWidget> widgets = defaultWidgets;
    final types = data
        .map((e) => HomeScreenWidget.fromString(e))
        .whereType<HomeScreenWidget>()
        .toList();
    if (types.isNotEmpty) {
      final existingTypes = types.map((w) => w.widgetType).toSet();
      widgets = [
        ...types,
        for (final fallback in defaultWidgets)
          if (!existingTypes.contains(fallback.widgetType))
            HomeScreenWidget(
              widgetType: fallback.widgetType,
              enabled: false,
            ),
      ];
    }
    this.widgets = BehaviorSubject.seeded(widgets);
  }

  void toggleWidget(int index, bool value) {
    if (widgets.value.length - 1 >= index) {
      final data = widgets.value;
      final widget = data[index];
      widget.enabled = value;
      data[index] = widget;
      savePreference(data);
      widgets.add(data);
    }
  }

  void reorder(int oldIndex, int newIndex) {
    final data = widgets.value;
    final HomeScreenWidget item = data.removeAt(oldIndex);
    data.insert(newIndex, item);
    savePreference(data);
    widgets.add(data);
  }

  void savePreference(List<HomeScreenWidget> data) {
    final enabledWidgets = data.map((e) => e.convertToString()).toList();
    getIt<UserPreferencesService>().save(
      UserPreference.homeWidgets,
      enabledWidgets,
    );
  }

  List<HomeScreenWidget> getEnabledWidgets() {
    return widgets.value.where((element) => element.enabled).toList();
  }

  bool widgetsEnabled() {
    return widgets.value.where((element) => element.enabled).isNotEmpty;
  }

  static Widget getWidget(WidgetType widgetType) {
    switch (widgetType) {
      case WidgetType.cafeterias:
        return const CafeteriaWidgetView();
      case WidgetType.calendar:
        return const CalendarHomeWidgetView();
      case WidgetType.departures:
        return const DeparturesHomeWidget();
      case WidgetType.studyRooms:
        return const StudyRoomWidgetView.closest();
      case WidgetType.events:
        return const EventsHomeWidgetView();
    }
  }

  static String getTitle(WidgetType widgetType, BuildContext context) {
    switch (widgetType) {
      case WidgetType.cafeterias:
        return context.tr("cafeteria");
      case WidgetType.calendar:
        return context.tr("calendar");
      case WidgetType.departures:
        return context.tr("departures");
      case WidgetType.studyRooms:
        return context.tr("nearestStudyRooms");
      case WidgetType.events:
        return context.tr("events");
    }
  }

  static List<HomeScreenWidget> get defaultWidgets => [
    HomeScreenWidget(widgetType: WidgetType.cafeterias),
    HomeScreenWidget(widgetType: WidgetType.calendar),
    HomeScreenWidget(widgetType: WidgetType.departures),
    HomeScreenWidget(widgetType: WidgetType.studyRooms),
    HomeScreenWidget(widgetType: WidgetType.events),
  ];

  void reset() {
    widgets.add(defaultWidgets);
    savePreference(defaultWidgets);
  }
}
