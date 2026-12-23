import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/shimmer_skeleton.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/load_more_footer.dart';
import '../data/catalog_models.dart';
import 'catalog_providers.dart';
import 'widgets/product_card.dart';

/// Product catalog screen connected to `GET /categories` and `GET /products`
/// with search, category, OCOP star, and sort filters plus infinite scroll.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(catalogFilterProvider).search ?? '';
    _scrollController.addListener(_onScroll);
    ref.listenManual(catalogFilterProvider, (previous, next) {
      final search = next.search ?? '';
      if (previous?.search != next.search &&
          _searchController.text.trim() != search) {
        _debounce?.cancel();
        _searchController.text = search;
      }
    });
    ref.listenManual(
      catalogSearchFocusProvider,
      (_, requested) {
        if (requested) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && ref.read(catalogSearchFocusProvider)) {
              ref.read(catalogSearchFocusProvider.notifier).state = false;
              _searchFocus.requestFocus();
            }
          });
        }
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      ref.read(catalogProductsProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) {
        return;
      }
      final current = ref.read(catalogFilterProvider);
      ref.read(catalogFilterProvider.notifier).state = current.copyWith(
        page: 1,
        search: value.trim().isEmpty ? null : value.trim(),
        clearSearch: value.trim().isEmpty,
      );
    });
  }

  void _resetFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {});
    ref.read(catalogFilterProvider.notifier).state =
        const CatalogProductQuery();
  }

  Future<void> _openSortSheet(CatalogSortBy currentSort) async {
    final selected = await showModalBottomSheet<CatalogSortBy>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Text(
                    'Sắp xếp nông sản',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ...CatalogSortBy.values.map(
                  (sort) {
                    final isCurrent = sort == currentSort;
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 20),
                      title: Text(
                        sort.label,
                        style: TextStyle(
                          fontWeight:
                              isCurrent ? FontWeight.w700 : FontWeight.w500,
                          color: isCurrent
                              ? AppColors.brandPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      trailing: isCurrent
                          ? Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: AppColors.brandPrimarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: AppColors.brandPrimary,
                              ),
                            )
                          : null,
                      onTap: () => Navigator.of(context).pop(sort),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      final current = ref.read(catalogFilterProvider);
      ref.read(catalogFilterProvider.notifier).state = current.copyWith(
        page: 1,
        sortBy: selected,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(catalogFilterProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final productsAsync = ref.watch(catalogProductsProvider);
    final productsController = ref.read(catalogProductsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nông sản OCOP'),
        actions: [
          if (filter.hasActiveFilters)
            TextButton(
              onPressed: _resetFilters,
              child: const Text('Xóa lọc'),
            ),
          IconButton(
            tooltip: 'Sắp xếp',
            onPressed: () => _openSortSheet(filter.sortBy),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surfaceCard,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    fillColor: AppColors.surfaceCanvas,
                    hintText: 'Tìm đặc sản OCOP',
                    hintStyle: const TextStyle(color: AppColors.textSecondary),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.borderSubtle,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.borderSubtle,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.brandPrimary,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _FilterPill(
                          label: 'Đặt trước',
                          selected: filter.isPreOrder == true,
                          selectedBg: AppColors.brandGoldSoft,
                          selectedFg: AppColors.brandGoldDark,
                          selectedBorder: AppColors.brandGold,
                          onTap: () {
                            ref.read(catalogFilterProvider.notifier).state =
                                filter.copyWith(
                              page: 1,
                              isPreOrder: filter.isPreOrder == true ? null : true,
                              clearIsPreOrder: filter.isPreOrder == true,
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _FilterPill(
                          label: 'Có sẵn',
                          selected: filter.isPreOrder == false,
                          selectedBg: AppColors.brandPrimarySoft,
                          selectedFg: AppColors.brandPrimary,
                          selectedBorder: AppColors.brandPrimary,
                          onTap: () {
                            ref.read(catalogFilterProvider.notifier).state =
                                filter.copyWith(
                              page: 1,
                              isPreOrder:
                                  filter.isPreOrder == false ? null : false,
                              clearIsPreOrder: filter.isPreOrder == false,
                            );
                          },
                        ),
                      ),
                      ...[5, 4, 3].map((star) {
                        final selected = filter.ocopStar == star;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterPill(
                            label: 'OCOP $star★',
                            selected: selected,
                            selectedBg: AppColors.brandGoldSoft,
                            selectedFg: AppColors.brandGoldDark,
                            selectedBorder: AppColors.brandGold,
                            onTap: () {
                              ref.read(catalogFilterProvider.notifier).state =
                                  filter.copyWith(
                                page: 1,
                                ocopStar: selected ? null : star,
                                clearOcopStar: selected,
                              );
                            },
                          ),
                        );
                      }),
                      ...categoriesAsync.maybeWhen(
                        data: (categories) => categories.map((category) {
                          final selected = filter.categoryId == category.id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _FilterPill(
                              label: category.name,
                              selected: selected,
                              selectedBg: AppColors.brandPrimarySoft,
                              selectedFg: AppColors.brandPrimaryDark,
                              selectedBorder: AppColors.brandPrimary,
                              onTap: () {
                                ref.read(catalogFilterProvider.notifier).state =
                                    filter.copyWith(
                                  page: 1,
                                  categoryId: selected ? null : category.id,
                                  clearCategory: selected,
                                );
                              },
                            ),
                          );
                        }),
                        orElse: () => const <Widget>[],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: productsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: ProductGridSkeleton(itemCount: 6),
              ),
              error: (error, _) => ErrorStateView(
                message: error is ApiException
                    ? error.message
                    : 'Không thể tải danh sách nông sản. Vui lòng thử lại.',
                onRetry: () =>
                    ref.read(catalogProductsProvider.notifier).refresh(),
              ),
              data: (paginated) {
                if (paginated.items.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.search_off_rounded,
                    title: 'Không tìm thấy nông sản phù hợp',
                    subtitle: filter.hasActiveFilters
                        ? 'Thử bỏ bớt bộ lọc hoặc nhập từ khóa khác.'
                        : 'Hiện chưa có nông sản OCOP nào đang mở bán.',
                    actionLabel: filter.hasActiveFilters ? 'Xóa bộ lọc' : null,
                    onAction: filter.hasActiveFilters ? _resetFilters : null,
                  );
                }

                return RefreshIndicator(
                  color: AppColors.brandPrimary,
                  onRefresh: () =>
                      ref.read(catalogProductsProvider.notifier).refresh(),
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        sliver: SliverToBoxAdapter(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${paginated.pagination.total} sản phẩm',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _openSortSheet(filter.sortBy),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        filter.sortBy.label,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.brandPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 18,
                                        color: AppColors.brandPrimary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 104),
                        sliver: SliverGrid(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final product = paginated.items[index];
                              return ProductCard(
                                product: product,
                                onTap: () =>
                                    context.push('/products/${product.id}'),
                              );
                            },
                            childCount: paginated.items.length,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: ProductCard.extentOf(context),
                          ),
                        ),
                      ),
                      if (productsController.hasLoadMoreError)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: LoadMoreFooter(
                              isLoading: false,
                              hasError: true,
                              onLoadMore: () => productsController.loadMore(
                                retry: true,
                              ),
                            ),
                          ),
                        )
                      else if (productsController.isLoadingMore)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 24),
                            child: Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.brandPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.selectedFg,
    required this.selectedBorder,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedBg;
  final Color selectedFg;
  final Color selectedBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? selectedBg : AppColors.surfaceCanvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? selectedBorder : AppColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? selectedFg : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
