import 'package:cached_network_image/cached_network_image.dart';
import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/campusComponent/model/student_group.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class StudentGroupLogo extends StatelessWidget {
  const StudentGroupLogo({
    super.key,
    required this.coverUrl,
    this.padding = const EdgeInsets.all(6),
    this.iconSize = 24,
  });

  final String coverUrl;
  final EdgeInsetsGeometry padding;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: Color.alphaBlend(
        colors.onSurface.withValues(alpha: 0.08),
        colors.surface,
      ),
      child: Center(
        child: Icon(
          Icons.groups_outlined,
          size: iconSize,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
    final url = coverUrl.trim();
    if (url.isEmpty) return placeholder;
    final isSvg = Uri.tryParse(url)?.path.toLowerCase().endsWith('.svg') ?? false;
    return ColoredBox(
      color: Colors.white,
      child: isSvg
          ? SvgPicture.network(
              url,
              fit: BoxFit.contain,
              imageBuilder: (context, child) => Padding(
                padding: padding,
                child: child,
              ),
              errorBuilder: (context, error, stack) => placeholder,
              placeholderBuilder: (context) => placeholder,
            )
          : CachedNetworkImage(
              imageUrl: url,
              imageBuilder: (context, imageProvider) => Padding(
                padding: padding,
                child: Image(image: imageProvider, fit: BoxFit.contain),
              ),
              placeholder: (context, _) => placeholder,
              errorWidget: (context, _, _) => placeholder,
            ),
    );
  }
}

class StudentClubCardView extends StatelessWidget {
  StudentClubCardView({
    super.key,
    StudentGroup? group,
    StudentClub? studentClub,
  }) : assert(
         group != null || studentClub != null,
         'Either group or studentClub must be provided',
       ),
       group = group ?? StudentGroup.fromClub(studentClub!);

  final StudentGroup group;

  static const coverHeight = 96.0;

  static double heightFor(BuildContext context) {
    final fontSize = Theme.of(context).textTheme.bodyMedium?.fontSize ?? 14;
    return coverHeight +
        1 +
        24 +
        (MediaQuery.textScalerOf(context).scale(fontSize) * 1.4 * 2).ceil();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(studentGroup, extra: group),
        child: body(context),
      ),
    );
  }

  Widget body(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: coverHeight,
          child: StudentGroupLogo(
            coverUrl: group.coverUrl,
            padding: const EdgeInsets.all(12),
            iconSize: 32,
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: Text(
                group.parsedName,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
