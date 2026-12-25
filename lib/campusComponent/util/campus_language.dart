import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

Language campusLanguageForLocale(Locale locale) =>
    locale.languageCode == 'de' ? Language.German : Language.English;

Language campusLanguageForContext(BuildContext context) =>
    campusLanguageForLocale(context.locale);
