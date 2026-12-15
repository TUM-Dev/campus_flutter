import 'package:campus_flutter/base/extensions/string_capitalize.dart';
import 'package:campus_flutter/base/util/string_parser.dart';
import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pbgrpc.dart';
import 'package:campus_flutter/campusComponent/view/news/news_links.dart';
import 'package:campus_flutter/campusComponent/view/news/news_thumbnail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NewsCardView extends ConsumerWidget {
  const NewsCardView({
    super.key,
    required this.news,
    required this.width,
    this.isCarousel = false,
  });

  final News news;
  final double width;
  final bool isCarousel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: NewsThumbnail(news: news)),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                news.title.capitalizeFirstLetter(),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                '${news.sourceTitle} · ${StringParser.dateFormatter(news.date.toDateTime(), context)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
    return Material(
      color:
          Theme.of(context).cardTheme.color ??
          Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: isCarousel
          ? content
          : InkWell(onTap: news.openAction(ref), child: content),
    );
  }
}
