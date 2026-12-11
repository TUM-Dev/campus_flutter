import 'dart:async';

import 'package:campus_flutter/studentCardComponent/model/card_availability.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/views/bar_code_view.dart';
import 'package:campus_flutter/studentCardComponent/views/card_notice_view.dart';
import 'package:campus_flutter/studentCardComponent/views/employee_information_view.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

/// The staff tab: the card, or why there is none.
class EmployeeCardPanel extends StatefulWidget {
  const EmployeeCardPanel({
    super.key,
    required this.card,
    required this.lastFetched,
    required this.onRetry,
    this.now = DateTime.now,
  });

  final EmployeeCard card;
  final DateTime? lastFetched;
  final VoidCallback onRetry;
  final DateTime Function() now;

  @override
  State<EmployeeCardPanel> createState() => _EmployeeCardPanelState();
}

class _EmployeeCardPanelState extends State<EmployeeCardPanel>
    with WidgetsBindingObserver {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The card can become too old while it is on screen.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isEmployeeCardStale(widget.lastFetched, widget.now())) {
      return CardNoticeView(
        title: context.tr("employeeCardStaleTitle"),
        message: context.tr("employeeCardStaleText"),
        actionLabel: context.tr("tryAgain"),
        onAction: widget.onRetry,
      );
    }
    if (widget.card.status == EmployeeCardStatus.noPhoto) {
      return CardNoticeView(
        title: context.tr("employeeCardNoPhotoTitle"),
        message: context.tr("employeeCardNoPhotoText"),
        actionLabel: context.tr("checkAgain"),
        onAction: widget.onRetry,
      );
    }
    return Column(
      children: [
        EmployeeInformationView(card: widget.card),
        if (widget.card.libraryCode case final payload?)
          BarCodeView(payload: payload),
      ],
    );
  }
}
