import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_api.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_api_endpoint.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_config.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_course_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'TUMonline endpoints and token storage use the selected environment',
    () {
      const quality = String.fromEnvironment('TUM_ENV') == 'quality';
      final host = quality ? 'quality.campus.tum.de' : 'campus.tum.de';
      final path = quality ? '/QSYSTEM_TUM/' : '/tumonline/';

      final api = TumOnlineApi(TumOnlineEndpointTokenConfirmation());
      expect(api.asURL().host, host);
      expect(api.asURL().path, '${path}wbservicesbasic.isTokenConfirmed');

      final course = TumOnlineCourseApi('123');
      expect(course.asURL().host, host);
      expect(
        course.asURL().path,
        '${path}ee/rest/slc.tm.cp/student/courses/123',
      );

      expect(TumOnlineConfig.portalUri, Uri.https(host, path));
      expect(TumOnlineConfig.tokenKey, quality ? 'token_quality' : 'token');
    },
  );
}
