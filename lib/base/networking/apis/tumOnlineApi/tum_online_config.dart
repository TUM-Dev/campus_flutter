import 'package:flutter/foundation.dart';

class TumOnlineConfig {
  static const isQuality =
      kDebugMode && String.fromEnvironment('TUM_ENV') == 'quality';

  static const host = isQuality ? 'quality.campus.tum.de' : 'campus.tum.de';
  static const path = isQuality ? 'QSYSTEM_TUM/' : 'tumonline/';
  static const tokenKey = isQuality ? 'token_quality' : 'token';

  static Uri get portalUri => Uri.https(host, path);
}
