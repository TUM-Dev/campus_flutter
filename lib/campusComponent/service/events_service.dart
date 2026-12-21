import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:campus_flutter/base/networking/base/grpc_client.dart';
import 'package:campus_flutter/main.dart';
import 'package:fixnum/fixnum.dart';
import 'package:protobuf/well_known_types/google/protobuf/timestamp.pb.dart';

class EventsService {
  static Future<(DateTime, List<Event>)> fetchEvents({
    Language? language,
    String? sourceId,
    Int64? clubId,
    DateTime? from,
    DateTime? until,
  }) async {
    final start = DateTime.now();
    final grpcClient = getIt<GrpcClient>();
    final request = ListEventsRequest(
      language: language,
      sourceId: sourceId,
      clubId: clubId,
      from: from == null ? null : Timestamp.fromDateTime(from.toUtc()),
      until: until == null ? null : Timestamp.fromDateTime(until.toUtc()),
    );
    final response = await grpcClient.listEvents(request);
    return (start, response.events);
  }

  static Future<(DateTime, List<NewsSource>)> fetchEventSources({
    Language? language,
  }) async {
    final start = DateTime.now();
    final grpcClient = getIt<GrpcClient>();
    final response = await grpcClient.listEventSources(
      ListEventSourcesRequest(language: language),
    );
    return (start, response.sources);
  }
}
