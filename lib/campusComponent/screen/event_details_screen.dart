import 'package:cached_network_image/cached_network_image.dart';
import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/util/url_launcher.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:campus_flutter/campusComponent/service/device_calendar_event_exporter.dart';
import 'package:campus_flutter/campusComponent/util/campus_language.dart';
import 'package:campus_flutter/campusComponent/util/event_formatting.dart';
import 'package:campus_flutter/campusComponent/view/studentClub/student_club_card_view.dart';
import 'package:campus_flutter/campusComponent/viewmodel/student_club_viewmodel.dart';
import 'package:device_calendar/device_calendar.dart' as dc;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class EventDetailsScreen extends ConsumerStatefulWidget {
  const EventDetailsScreen({
    super.key,
    required this.event,
    this.calendarExporter,
  });

  final Event event;
  final DeviceCalendarEventExporter? calendarExporter;

  @override
  ConsumerState<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends ConsumerState<EventDetailsScreen> {
  bool _exporting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.event.hasClubId()) {
      ref
          .read(studentClubViewModel)
          .fetchStudentGroups(
            false,
            language: campusLanguageForContext(context),
          );
    }
  }

  Future<void> _addToDeviceCalendar() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final exporter = widget.calendarExporter ?? DeviceCalendarEventExporter();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final calendars = await exporter.getWritableCalendars();
      if (!mounted) return;
      if (calendars.isEmpty) {
        messenger.showSnackBar(
          SnackBar(content: Text(context.tr('noWritableCalendar'))),
        );
        return;
      }
      dc.Calendar? selected = calendars.length == 1 ? calendars.first : null;
      selected ??= await showModalBottomSheet<dc.Calendar>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  sheetContext.tr('selectCalendar'),
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              for (final calendar in calendars)
                ListTile(
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(calendar.name ?? calendar.id ?? ''),
                  subtitle: calendar.accountName != null
                      ? Text(calendar.accountName!)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(calendar),
                ),
            ],
          ),
        ),
      );
      if (selected == null || selected.id == null || !mounted) return;
      final success = await exporter.exportEvent(
        widget.event,
        calendarId: selected.id!,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            context.tr(success ? 'addedToCalendar' : 'failedToAddToCalendar'),
          ),
        ),
      );
    } on DeviceCalendarPermissionDeniedException {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(context.tr('calendarPermissionDenied'))),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(context.tr('failedToAddToCalendar'))),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final colors = Theme.of(context).colorScheme;
    final ongoing = isEventOngoing(event, DateTime.now());
    final description = plainTextFromHtml(event.description);
    final link = event.link.trim();
    final location = event.location.trim();
    final organizer = event.organizer.trim();

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('eventDetails'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (event.imageUrl.trim().isNotEmpty)
                  GestureDetector(
                    onTap: () => context.push(
                      networkImage,
                      extra: (event.imageUrl.trim(), null),
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: CachedNetworkImage(
                        imageUrl: event.imageUrl.trim(),
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (ongoing) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? const Color(0xFF1F4E46)
                                : const Color(0xFF00796B),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            context.tr('ongoing'),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        event.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.schedule_outlined),
                              title: Text(
                                formatEventDateTimeRange(event, context),
                              ),
                            ),
                            if (location.isNotEmpty) ...[
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(Icons.location_on_outlined),
                                title: Text(location),
                                trailing: const Icon(Icons.search, size: 20),
                                onTap: () =>
                                    context.push(roomSearch, extra: location),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _organizerSection(event, organizer),
                      if (event.sourceId.trim().isNotEmpty &&
                          event.sourceTitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ActionChip(
                          color: WidgetStatePropertyAll(
                            Theme.of(context).cardTheme.color ?? colors.surface,
                          ),
                          side: BorderSide(color: colors.outlineVariant),
                          labelStyle: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: colors.onSurface),
                          avatar: const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                          ),
                          label: Text(event.sourceTitle),
                          onPressed: () =>
                              context.push(events, extra: event.sourceId),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: _exporting ? null : _addToDeviceCalendar,
                            icon: const Icon(Icons.event_available_outlined),
                            label: Text(context.tr('addToCalendar')),
                          ),
                          if (link.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: () => UrlLauncher.urlString(link, ref),
                              icon: const Icon(Icons.open_in_new),
                              label: Text(context.tr('openWebsite')),
                            ),
                        ],
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          context.tr('description'),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        SelectableLinkify(
                          text: description,
                          style: Theme.of(context).textTheme.bodyLarge,
                          onOpen: (linkElement) =>
                              UrlLauncher.urlString(linkElement.url, ref),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _organizerSection(Event event, String organizer) {
    final clubVM = ref.watch(studentClubViewModel);
    return StreamBuilder<List<StudentGroupCollection>?>(
      stream: clubVM.clubCollections,
      builder: (context, _) {
        final linkedGroup = event.hasClubId()
            ? clubVM.groupForClubId(event.clubId)
            : null;
        if (linkedGroup != null) {
          return Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: SizedBox(
                width: 40,
                height: 40,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: StudentGroupLogo(coverUrl: linkedGroup.coverUrl),
                ),
              ),
              title: Text(linkedGroup.parsedName),
              subtitle: Text(context.tr('viewGroupAndEvents')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(studentGroup, extra: linkedGroup),
            ),
          );
        }
        if (organizer.isEmpty) return const SizedBox.shrink();
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: Text(organizer),
            subtitle: Text(context.tr('organizer')),
          ),
        );
      },
    );
  }
}
