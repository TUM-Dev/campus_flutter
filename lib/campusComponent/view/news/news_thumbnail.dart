import 'package:cached_network_image/cached_network_image.dart';
import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/campusComponent/view/news/news_links.dart';
import 'package:flutter/widgets.dart';

class NewsThumbnail extends StatelessWidget {
  const NewsThumbnail({super.key, required this.news});

  final News news;

  @override
  Widget build(BuildContext context) {
    final image = news.previewImage;
    final placeholder = Image.asset(
      'assets/images/placeholders/news_placeholder.png',
      fit: BoxFit.cover,
      width: double.infinity,
    );
    if (image == null) return placeholder;
    return CachedNetworkImage(
      imageUrl: image.toString(),
      fadeOutDuration: Duration.zero,
      fadeInDuration: Duration.zero,
      placeholder: (context, _) => placeholder,
      errorWidget: (context, _, _) => placeholder,
      fit: BoxFit.cover,
    );
  }
}
