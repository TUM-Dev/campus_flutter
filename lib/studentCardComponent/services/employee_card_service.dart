import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_api.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_api_endpoint.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_api_exception.dart';
import 'package:campus_flutter/base/networking/base/rest_client.dart';
import 'package:campus_flutter/main.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';

class EmployeeCardService {
  static Future<(DateTime?, List<EmployeeCard>)> fetchEmployeeCard(
    bool forcedRefresh,
  ) async {
    RestClient restClient = getIt<RestClient>();
    final response = await restClient
        .getWithException<EmployeeCards, TumOnlineApi, TumOnlineApiException>(
          TumOnlineApi(TumOnlineEndpointEmployeeCard()),
          EmployeeCards.fromJson,
          TumOnlineApiException.fromJson,
          forcedRefresh,
        );

    return (response.saved, response.data.cards);
  }
}
