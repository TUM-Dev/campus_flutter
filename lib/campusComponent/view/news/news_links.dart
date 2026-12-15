import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/routing/routes.dart';
import 'package:campus_flutter/base/util/url_launcher.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

extension NewsLinks on News {
  static final _imagePath = RegExp(
    r'\.(jpe?g|png|gif|webp|avif)$',
    caseSensitive: false,
  );

  static Uri? _webUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return uri;
  }

  Uri? get previewImage {
    final thumbnail = _webUrl(imageUrl);
    // Older entries use the source icon as a placeholder and link to a poster.
    if (thumbnail != null && !thumbnail.path.endsWith('/src_1.png')) {
      return thumbnail;
    }
    final source = _webUrl(link);
    return source != null && _imagePath.hasMatch(source.path) ? source : null;
  }

  VoidCallback? openAction(WidgetRef ref) {
    final source = _webUrl(link);
    final image = previewImage;
    if (source != null &&
        source != image &&
        !_imagePath.hasMatch(source.path)) {
      return () => UrlLauncher.url(source, ref);
    }
    final poster = source ?? image;
    if (poster == null) return null;
    return () =>
        ref.context.push(networkImage, extra: (poster.toString(), null));
  }
}
