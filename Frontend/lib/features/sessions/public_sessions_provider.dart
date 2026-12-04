import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/session_repository.dart';

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }
}

final selectedCategoryProvider = NotifierProvider<CategoryNotifier, String>(
  CategoryNotifier.new,
);

class CategoryNotifier extends Notifier<String> {
  @override
  String build() => 'SEMUA';

  void setCategory(String category) {
    state = category;
  }
}

final publicSessionsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final category = ref.watch(selectedCategoryProvider);
      final searchQuery = ref.watch(searchQueryProvider);

      return ref
          .watch(sessionRepositoryProvider)
          .list(
            subject: category == 'SEMUA' ? null : category,
            q: searchQuery.isEmpty ? null : searchQuery,
          );
    });
