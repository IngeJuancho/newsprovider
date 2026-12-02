import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void updateQuery(String query) {
    state = query;
  }

  void clear() {
    state = '';
  }
}

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(() {
  return SearchQueryNotifier();
});

final searchResultsProvider = FutureProvider<List<Article>>((ref) async {
  final query = ref.watch(searchQueryProvider).trim();
  final repository = ref.watch(newsRepositoryProvider);

  if (query.isEmpty) {
    return ref.watch(feedArticlesProvider.future);
  }

  return repository.searchLiveArticles(query);
});
