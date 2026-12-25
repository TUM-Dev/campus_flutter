import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/networking/base/grpc_client.dart';
import 'package:campus_flutter/main.dart';

class StudentClubService {
  static Future<(DateTime?, ListStudentGroupReply)> fetchStudentGroups(
    Language? language,
    bool forceRefresh,
  ) async {
    final start = DateTime.now();
    final grpcClient = getIt<GrpcClient>();
    final response = await grpcClient.listStudentGroup(
      ListStudentGroupRequest(language: language),
    );
    return (start, response);
  }

  static Future<(DateTime?, List<StudentClubCollection>)> fetchStudentClubs(
    Language? language,
    bool forceRefresh,
  ) async {
    final result = await fetchStudentGroups(language, forceRefresh);
    return (result.$1, result.$2.studentClubs);
  }
}
