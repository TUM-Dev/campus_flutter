import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

/// Keeps `intl` on the language the app is displayed in.
///
/// `intl` otherwise defaults to the device locale, and formatters without an
/// explicit locale (including those inside Syncfusion) throw if it has no data
/// for that locale, e.g. `lb_LU` or `ksh_DE`.
void syncIntlLocale(BuildContext context) {
  Intl.defaultLocale = context.locale.languageCode;
}
