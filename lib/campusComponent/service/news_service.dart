import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pbgrpc.dart';
import 'package:campus_flutter/base/networking/base/grpc_client.dart';
import 'package:campus_flutter/main.dart';
import 'package:protobuf/well_known_types/google/protobuf/timestamp.pb.dart';

class NewsService {
  static Future<(DateTime?, List<News>)> fetchRecentNews(
    bool forcedRefresh, {
    Language? language,
  }) async {
    final start = DateTime.now();
    GrpcClient grpcClient = getIt<GrpcClient>();
    final news = await grpcClient.listNews(
      ListNewsRequest(
        oldestDateAt: Timestamp.fromDateTime(
          DateTime(
            start.year,
            start.month,
            start.day,
          ).subtract(const Duration(days: 30)),
        ),
        language: language,
      ),
    );
    return (start, news.news);
  }

  static Future<(DateTime?, List<News>)> fetchNews(
    bool forcedRefresh, {
    Language? language,
  }) async {
    final start = DateTime.now();
    GrpcClient grpcClient = getIt<GrpcClient>();
    final news = await grpcClient.listNews(ListNewsRequest(language: language));
    return (start, news.news);
  }

  static Future<(DateTime?, List<NewsSource>)> fetchNewsSources(
    bool forcedRefresh, {
    Language? language,
  }) async {
    final start = DateTime.now();
    GrpcClient grpcClient = getIt<GrpcClient>();
    final response = await grpcClient.listNewsSources(
      ListNewsSourcesRequest(language: language),
    );
    return (start, response.sources);
  }

  static Future<(DateTime?, List<News>)> fetchNewsForSource(
    int sourceId, {
    Language? language,
  }) async {
    final start = DateTime.now();
    GrpcClient grpcClient = getIt<GrpcClient>();
    final response = await grpcClient.listNews(
      ListNewsRequest(newsSource: sourceId, language: language),
    );
    return (start, response.news);
  }
}
