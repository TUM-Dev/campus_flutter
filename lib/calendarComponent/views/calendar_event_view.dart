import 'package:campus_flutter/base/util/diagonalStripePattern/diagonal_stripe_pattern_view.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_display_item.dart';
import 'package:campus_flutter/calendarComponent/model/calendar_event.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:material_ui/material_ui.dart';

class CalendarEventView extends StatelessWidget {
  const CalendarEventView({
    super.key,
    required this.calendarEvent,
    required this.bounds,
    this.isMonthly = false,
  });

  final CalendarEvent calendarEvent;
  final Rect bounds;
  final bool isMonthly;

  @override
  Widget build(BuildContext context) {
    if (!(calendarEvent.isVisible ?? true)) {
      return _hiddenCalendarEvent(context);
    } else {
      return _visibleCalendarEvent(context);
    }
  }

  Widget _hiddenCalendarEvent(BuildContext context) {
    return ClipRect(
      child: SizedBox(
        height: bounds.height,
        width: bounds.width,
        child: Stack(
          children: [
            DiagonalStripePatternView(
              stripeColor: calendarEvent.getColor(),
              bgColor: calendarEvent.getColor().withValues(
                alpha: Theme.of(context).brightness == Brightness.light
                    ? 0.625
                    : 0.5,
              ),
            ),
            _content(context),
          ],
        ),
      ),
    );
  }

  Widget _visibleCalendarEvent(BuildContext context) {
    return ClipRect(
      child: Container(
        height: bounds.height,
        width: bounds.width,
        decoration: BoxDecoration(color: calendarEvent.getColor()),
        child: _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final padding = 2.5;
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
      color: Colors.white,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );

    return Padding(
      padding: EdgeInsets.only(
        top: padding,
        left: padding,
        right: padding,
        bottom: 2.5,
      ),
      child: isMonthly
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _text(style, padding, context)),
                _timePeriod(style),
              ],
            )
          : _text(style, padding, context),
    );
  }

  Widget _text(TextStyle? style, double padding, BuildContext context) {
    final lineLimit = _calculateLineLimit(style, padding);

    return Text(
      calendarEvent.subject,
      style: style,
      maxLines: lineLimit == null || lineLimit < 1 ? 1 : lineLimit,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _timePeriod(TextStyle? style) {
    return Text(calendarEvent.timePeriod, style: style, maxLines: 1);
  }

  int? _calculateLineLimit(TextStyle? style, double padding) {
    var absoluteHeight = bounds.height - padding * 2;

    if (style == null) {
      return null;
    }

    final lineHeight = (style.height ?? 0.0) * (style.fontSize ?? 0.0);

    if (lineHeight == 0.0) {
      return null;
    }

    if (isMonthly) {
      absoluteHeight = absoluteHeight - lineHeight;
    }

    final lineLimit = (absoluteHeight / lineHeight).floor();
    if (lineLimit < 1) {
      return 1;
    }

    return lineLimit;
  }
}

class CampusCalendarEventView extends StatelessWidget {
  const CampusCalendarEventView({
    super.key,
    required this.item,
    required this.bounds,
    this.isMonthly = false,
  });

  final CampusCalendarItem item;
  final Rect bounds;
  final bool isMonthly;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xFF1B3A37)
        : const Color(0xFFE0F2F1);
    final accentColor = isDark
        ? const Color(0xFF4DB6AC)
        : const Color(0xFF00796B);
    final fgColor = isDark
        ? const Color(0xFFB2DFDB)
        : const Color(0xFF004D40);
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
      color: fgColor,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );
    return ClipRect(
      child: Container(
        height: bounds.height,
        width: bounds.width,
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            left: BorderSide(color: accentColor, width: 3),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: isMonthly
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.event, size: 12, color: fgColor),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            item.subject,
                            style: style,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatEventTimeOnly(item.event, context),
                    style: style.copyWith(fontWeight: FontWeight.w400),
                    maxLines: 1,
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(Icons.event, size: 12, color: fgColor),
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      item.subject,
                      style: style,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

Widget buildCalendarAppointmentWidget(
  Object appointment,
  Rect bounds, {
  bool isMonthly = false,
}) {
  if (appointment is CampusCalendarItem) {
    return CampusCalendarEventView(
      item: appointment,
      bounds: bounds,
      isMonthly: isMonthly,
    );
  }
  final calendarEvent = appointment is PersonalCalendarItem
      ? appointment.event
      : appointment as CalendarEvent;
  return CalendarEventView(
    calendarEvent: calendarEvent,
    bounds: bounds,
    isMonthly: isMonthly,
  );
}
