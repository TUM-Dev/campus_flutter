import 'package:campus_flutter/base/enums/search_category.dart';
import 'package:campus_flutter/base/util/string_parser.dart';
import 'package:campus_flutter/campusComponent/view/news/news_links.dart';
import 'package:campus_flutter/campusComponent/view/news/news_thumbnail.dart';
import 'package:campus_flutter/searchComponent/viewModels/search_viewmodel.dart';
import 'package:campus_flutter/searchComponent/viewModels/searchableViewModels/news_search_viewmodel.dart';
import 'package:campus_flutter/searchComponent/views/search_result_card_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NewsSearchResultView extends ConsumerWidget {
  const NewsSearchResultView({super.key, required this.searchVM});

  final Provider<SearchViewModel> searchVM;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SearchResultCardView<NewsSearchViewModel, NewsSearch>(
      searchCategory: SearchCategory.news,
      searchVM: searchVM,
      searchCategoryVM: newsSearchViewModel,
      body: (newsSearch) {
        final news = newsSearch.news;
        return ListTile(
          leading: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            child: AspectRatio(
              aspectRatio: 2,
              child: NewsThumbnail(news: news),
            ),
          ),
          title: Text(news.title),
          subtitle: Text(
            StringParser.dateFormatter(news.date.toDateTime(), context),
          ),
          onTap: news.openAction(ref),
        );
      },
    );
  }
}
