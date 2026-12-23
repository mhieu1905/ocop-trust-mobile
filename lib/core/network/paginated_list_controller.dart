import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_page.dart';

typedef PageLoader<T> = Future<ApiPage<T>> Function(int page);

class PaginatedList<T> {
  const PaginatedList({
    required this.items,
    required this.page,
    required this.hasNextPage,
    this.isLoadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<T> items;
  final int page;
  final bool hasNextPage;
  final bool isLoadingMore;
  final bool loadMoreFailed;
}

class PaginatedListController<T, Filter>
    extends AutoDisposeFamilyAsyncNotifier<PaginatedList<T>, Filter> {
  PaginatedListController(this._createLoader, this._itemId);

  final PageLoader<T>? Function(Ref ref, Filter filter) _createLoader;
  final String Function(T item) _itemId;
  PageLoader<T>? _loadPage;
  int _generation = 0;

  @override
  Future<PaginatedList<T>> build(Filter filter) async {
    ref.onDispose(() => _generation++);
    final loadPage = _loadPage = _createLoader(ref, filter);
    if (loadPage == null) {
      return PaginatedList<T>(items: [], page: 1, hasNextPage: false);
    }

    final first = await loadPage(1);
    return PaginatedList<T>(
      items: first.items,
      page: 1,
      hasNextPage: first.hasNextPage,
    );
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    final loadPage = _loadPage;
    if (loadPage == null ||
        current == null ||
        state.isLoading ||
        current.isLoadingMore ||
        !current.hasNextPage) {
      return;
    }

    final generation = _generation;
    final nextPage = current.page + 1;
    state = AsyncData(
      PaginatedList<T>(
        items: current.items,
        page: current.page,
        hasNextPage: true,
        isLoadingMore: true,
      ),
    );

    try {
      final next = await loadPage(nextPage);
      if (generation != _generation) return;
      final seen = current.items.map(_itemId).toSet();
      state = AsyncData(
        PaginatedList<T>(
          items: [
            ...current.items,
            ...next.items.where((item) => seen.add(_itemId(item))),
          ],
          page: nextPage,
          hasNextPage: next.hasNextPage,
        ),
      );
    } catch (_) {
      if (generation != _generation) return;
      state = AsyncData(
        PaginatedList<T>(
          items: current.items,
          page: current.page,
          hasNextPage: true,
          loadMoreFailed: true,
        ),
      );
    }
  }
}
