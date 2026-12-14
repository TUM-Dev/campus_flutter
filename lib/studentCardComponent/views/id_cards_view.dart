import 'package:campus_flutter/base/enums/error_handling_view_type.dart';
import 'package:campus_flutter/base/errorHandling/error_handling_router.dart';
import 'package:campus_flutter/base/extensions/context.dart';
import 'package:campus_flutter/base/util/delayed_loading_indicator.dart';
import 'package:campus_flutter/base/util/last_updated_text.dart';
import 'package:campus_flutter/base/util/refresh_button.dart';
import 'package:campus_flutter/personComponent/viewModel/profile_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/model/card_availability.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/employee_card_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/student_card_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/views/bar_code_view.dart';
import 'package:campus_flutter/studentCardComponent/views/card_notice_view.dart';
import 'package:campus_flutter/studentCardComponent/views/employee_card_panel.dart';
import 'package:campus_flutter/studentCardComponent/views/information_view.dart';
import 'package:campus_flutter/studentCardComponent/views/student_card_message.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum _CardTab { studies, employment }

/// The sheet with the user's digital ID cards: study card, staff card or both.
class IdCardsView extends ConsumerStatefulWidget {
  const IdCardsView({super.key});

  @override
  ConsumerState<IdCardsView> createState() => _IdCardsViewState();
}

class _IdCardsViewState extends ConsumerState<IdCardsView> {
  /// The tab the user picked, `null` before the first tap.
  _CardTab? _selectedTab;

  @override
  void initState() {
    super.initState();
    // Reloads a card that is older than the cache allows.
    ref.read(studentCardViewModel).fetch(false);
    ref.read(employeeCardViewModel).fetch(false);
    // The app bar opens this sheet, possibly before the profile is there.
    ref.read(profileViewModel).fetch(false);
  }

  void _refresh() {
    ref.read(studentCardViewModel).fetch(true);
    ref.read(employeeCardViewModel).fetch(true);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: ref.watch(studentCardViewModel).studentCard,
      builder: (context, student) => StreamBuilder(
        stream: ref.watch(employeeCardViewModel).employeeCard,
        builder: (context, employee) => StreamBuilder(
          stream: ref.watch(profileViewModel).profile,
          builder: (context, profile) => _content(
            context,
            student,
            employee,
            profilePending: profile.data == null && !profile.hasError,
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    AsyncSnapshot<List<StudentCard>?> student,
    AsyncSnapshot<List<EmployeeCard>?> employee, {
    required bool profilePending,
  }) {
    final employeeCard = visibleEmployeeCard(employee.data);
    var layout = resolveCardsLayout(
      hasStudentCard: student.data?.isNotEmpty,
      studentFailed: student.hasError,
      hasEmployeeCard: employee.data == null ? null : employeeCard != null,
      employeeFailed: employee.hasError,
      mayBeStaff: _obfuscatedId == null || _hasPersonGroup("3"),
    );

    // What is shown without any card depends on who is asking.
    if (profilePending &&
        (layout == CardsLayout.none || layout == CardsLayout.employeeError)) {
      layout = CardsLayout.loading;
    }

    // A failed study card must not be what staff see first.
    final tab =
        _selectedTab ??
        (student.hasError ? _CardTab.employment : _CardTab.studies);
    final showsEmployee =
        layout == CardsLayout.employee ||
        (layout == CardsLayout.both && tab == _CardTab.employment);

    return Column(
      children: [
        _header(context, showsEmployee),
        if (layout == CardsLayout.both) _switch(context, tab),
        Expanded(
          child: switch (layout) {
            CardsLayout.loading => const DelayedLoadingIndicator(
              name: "StudentCard",
            ),
            CardsLayout.studentError => _error(student),
            CardsLayout.employeeError => _error(employee),
            // The message centres itself, so it is not put in a scroll view.
            CardsLayout.none when _hasPersonGroup("5") => studentCardMessage(
              context,
            ),
            CardsLayout.none => _scrollable(_none(context)),
            // A full screen error view must not be inside a scroll view.
            CardsLayout.both when !showsEmployee && student.hasError => _error(
              student,
            ),
            CardsLayout.student ||
            CardsLayout.employee ||
            CardsLayout.both => _scrollable(
              showsEmployee
                  ? EmployeeCardPanel(
                      card: employeeCard!,
                      lastFetched: ref
                          .read(employeeCardViewModel)
                          .lastFetched
                          .value,
                      onRetry: _refresh,
                    )
                  : _studentCard(student.data!.first),
            ),
          },
        ),
      ],
    );
  }

  /// Not Profile.personGroup, which asserts that the ID is present and well
  /// formed.
  bool _hasPersonGroup(String group) =>
      _obfuscatedId?.startsWith("$group*") ?? false;

  String? get _obfuscatedId =>
      ref.read(profileViewModel).profile.valueOrNull?.obfuscatedID;

  Widget _scrollable(Widget child) => SingleChildScrollView(
    padding: EdgeInsets.only(bottom: context.padding),
    child: child,
  );

  Widget _studentCard(StudentCard data) {
    return Column(
      children: [
        InformationView(studentCard: data),
        if (data.libraryCode ?? data.libraryID case final payload?)
          BarCodeView(payload: payload),
      ],
    );
  }

  Widget _none(BuildContext context) {
    return CardNoticeView(
      title: context.tr("noCardTitle"),
      message: context.tr("noCardText"),
      actionLabel: context.tr("checkAgain"),
      onAction: _refresh,
    );
  }

  Widget _error(AsyncSnapshot<Object?> snapshot) {
    return ErrorHandlingRouter(
      error: snapshot.error!,
      stackTrace: snapshot.stackTrace,
      errorHandlingViewType: ErrorHandlingViewType.fullScreen,
      retry: _refresh,
    );
  }

  Widget _switch(BuildContext context, _CardTab tab) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.padding),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<_CardTab>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: _CardTab.studies,
              label: Text(context.tr("cardStudies")),
            ),
            ButtonSegment(
              value: _CardTab.employment,
              label: Text(context.tr("cardEmployment")),
            ),
          ],
          selected: {tab},
          onSelectionChanged: (selection) =>
              setState(() => _selectedTab = selection.single),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool showsEmployee) {
    final DateTime? lastFetched = showsEmployee
        ? ref.read(employeeCardViewModel).lastFetched.value
        : ref.read(studentCardViewModel).lastFetched.value;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        RefreshButton(
          padding: EdgeInsets.symmetric(horizontal: context.padding),
          isLoading: showsEmployee
              ? ref.read(employeeCardViewModel).isLoading
              : ref.read(studentCardViewModel).isLoading,
          onRefresh: _refresh,
          key: ValueKey(showsEmployee),
        ),
        if (lastFetched != null) Expanded(child: LastUpdatedText(lastFetched)),
        IconButton(
          padding: EdgeInsets.symmetric(horizontal: context.padding),
          onPressed: () => context.pop(),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
}
