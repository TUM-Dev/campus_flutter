import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pbgrpc.dart';
import 'package:campus_flutter/campusComponent/service/news_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

final newsViewModel = Provider((ref) => NewsViewModel());

class NewsViewModel {
  BehaviorSubject<Map<String, List<News>>?> newsBySource =
      BehaviorSubject.seeded(null);
  BehaviorSubject<List<News>?> news = BehaviorSubject.seeded(null);
  BehaviorSubject<List<NewsSource>?> sources = BehaviorSubject.seeded(null);

  final BehaviorSubject<DateTime?> lastFetched = BehaviorSubject.seeded(null);

  final Map<String, NewsSource> _sourcesById = {};
  Language? _loadedLanguage;

  NewsSource? sourceById(String sourceId) => _sourcesById[sourceId];

  List<NewsSource> newsCapableSourcesFor(List<String> linkedSourceIds) {
    final result = <NewsSource>[];
    final seen = <String>{};
    for (final id in linkedSourceIds) {
      if (!seen.add(id)) continue;
      final source = _sourcesById[id];
      if (source != null) {
        result.add(source);
      }
    }
    return result;
  }

  List<News> cachedNewsForSources(Set<String> sourceIds) {
    if (sourceIds.isEmpty) return const [];
    return (news.value ?? const <News>[])
        .where((item) => sourceIds.contains(item.sourceId))
        .toList(growable: false);
  }

  void setSourcesForTesting(List<NewsSource> list) {
    _sourcesById
      ..clear()
      ..addEntries(list.map((s) => MapEntry(s.source, s)));
    sources.add(list);
  }

  Future fetch(bool forcedRefresh, {Language? language}) async {
    if (!forcedRefresh &&
        language != null &&
        _loadedLanguage == language &&
        news.value != null &&
        sources.value != null) {
      return;
    }
    try {
      final newsFuture = NewsService.fetchRecentNews(
        forcedRefresh,
        language: language,
      );
      final sourcesFuture = NewsService.fetchNewsSources(
        forcedRefresh,
        language: language,
      ).then<(DateTime?, List<NewsSource>)?>(
        (value) => value,
        onError: (_) => null,
      );
      final value = await newsFuture;
      final sourcesValue = await sourcesFuture;

      _loadedLanguage = language;
      lastFetched.add(value.$1);
      final items = List<News>.of(value.$2)
        ..sort((news1, news2) {
          final date1 = news1.date.toDateTime();
          final date2 = news2.date.toDateTime();
          return date2.compareTo(date1);
        });
      if (sourcesValue != null) {
        _sourcesById
          ..clear()
          ..addEntries(sourcesValue.$2.map((s) => MapEntry(s.source, s)));
        sources.add(sourcesValue.$2);
      }
      newsBySource.add(mapNewsBySource(items));
      news.add(items);
    } catch (error, stack) {
      news.addError(error, stack);
      newsBySource.addError(error, stack);
    }
  }

  Map<String, List<News>> mapNewsBySource(List<News> news) {
    Map<String, List<News>> mappedNews = {};

    for (var item in news) {
      final key = item.sourceId.isNotEmpty ? item.sourceId : item.sourceTitle;
      mappedNews.putIfAbsent(key, () => []).add(item);
    }

    return mappedNews;
  }

  List<News> latestFiveNews() {
    if (news.value != null) {
      final items = List<News>.of(news.value!);
      Set<String> seenTitles = {};
      items.retainWhere((element) {
        if (seenTitles.contains(element.title)) {
          return false;
        } else {
          seenTitles.add(element.title);
          return true;
        }
      });
      items.sort(
        (news1, news2) =>
            news2.date.toDateTime().compareTo(news1.date.toDateTime()),
      );
      if (items.length > 5) {
        return items.sublist(0, 5).toList();
      } else {
        return items;
      }
    } else {
      return [];
    }
  }
}
