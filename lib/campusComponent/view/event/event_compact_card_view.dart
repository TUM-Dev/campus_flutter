import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EventDateBadge extends StatelessWidget {
  const EventDateBadge({
    super.key,
    required this.event,
    this.width = 48,
    this.height = 54,
  });

  final Event event;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final ongoing = isEventOngoing(event, now);
    final start = eventStartLocal(event);
    final month = DateFormat.MMM(context.locale.languageCode)
        .format(start)
        .replaceAll('.', '')
        .toUpperCase();
    final day = start.day.toString();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = ongoing
        ? (isDark ? const Color(0xFF1F4E46) : const Color(0xFF00796B))
        : colors.primary;
    final foreground = Colors.white;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              ongoing ? context.tr('now') : month,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              day,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class EventCompactCardView extends StatelessWidget {
  const EventCompactCardView({
    super.key,
    required this.event,
    this.isCarousel = false,
  });

  final Event event;
  final bool isCarousel;

  static double heightFor(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context).textTheme;
    final titleSize = scaler.scale(theme.titleSmall?.fontSize ?? 14);
    final bodySize = scaler.scale(theme.bodySmall?.fontSize ?? 12);
    // Padding (20) + 2 title lines + gaps (5) + 2 subtitle/location lines + safety margin (8).
    return (titleSize * 1.25 * 2 + bodySize * 1.2 * 2 + 34).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final organizer = eventOrganizerOrSource(event);
    final time = formatEventTimeOnly(event, context);
    final subtitle = organizer.isNotEmpty ? '$time · $organizer' : time;
    final location = event.location.trim();

    final content = Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          EventDateBadge(event: event),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (location.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          location,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: colors.onSurfaceVariant,
                                height: 1.2,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return Material(
      color:
          Theme.of(context).cardTheme.color ??
          colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: isCarousel
          ? content
          : InkWell(
              onTap: () => context.push(eventDetails, extra: event),
              child: content,
            ),
    );
  }
}
