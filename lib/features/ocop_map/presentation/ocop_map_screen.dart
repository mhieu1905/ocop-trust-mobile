import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/ocop_star_badge.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../data/ocop_map_api.dart';
import '../data/ocop_map_models.dart';
import '../data/vietnam_provinces_map_data.dart';

/// Interactive 34-Province Vietnam OCOP Map screen (`/ocop-map`) powered by
/// `GET /ocop-map/summary` and `GET /products?provinceCode=...`.
class OcopMapScreen extends ConsumerStatefulWidget {
  const OcopMapScreen({super.key});

  @override
  ConsumerState<OcopMapScreen> createState() => _OcopMapScreenState();
}

class _OcopMapScreenState extends ConsumerState<OcopMapScreen> {
  static final Map<String, ui.Path> _cachedPaths = <String, ui.Path>{
    for (final shape in kVietnamProvinceShapes)
      shape.code: parseSvgPolygonPath(shape.pathData),
  };

  String _selectedRegion = 'ALL'; // ALL, NORTH, CENTRAL, SOUTH
  int? _selectedStar; // null, 5, 4, 3
  String? _selectedProvinceCode;

  void _openCatalogForProvince(String provinceCode) {
    ref.read(catalogFilterProvider.notifier).state = CatalogProductQuery(
      provinceCode: provinceCode,
      ocopStar: _selectedStar,
    );
    context.go('/catalog');
  }

  Future<void> _selectProvince(
    VietnamProvinceShape shape,
    OcopMapProvinceSummaryModel? stats,
  ) async {
    await HapticFeedback.selectionClick();
    setState(() => _selectedProvinceCode = shape.code);
    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.62,
          minChildSize: 0.42,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return _ProvinceDetailSheet(
              shape: shape,
              stats: stats,
              selectedStar: _selectedStar,
              scrollController: scrollController,
              onExploreAll: () {
                Navigator.of(sheetCtx).pop();
                _openCatalogForProvince(shape.code);
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(ocopMapSummaryProvider(_selectedStar));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bản đồ Nông sản OCOP'),
        actions: [
          IconButton(
            tooltip: 'Tải lại dữ liệu',
            onPressed: () =>
                ref.invalidate(ocopMapSummaryProvider(_selectedStar)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const LoadingStateView(
          message: 'Đang tải bản đồ đặc sản 34 Tỉnh/Thành...',
        ),
        error: (error, _) => ErrorStateView(
          message: error is ApiException
              ? error.message
              : 'Không thể tải dữ liệu Bản đồ OCOP.',
          onRetry: () => ref.invalidate(ocopMapSummaryProvider(_selectedStar)),
        ),
        data: (summary) {
          final statsByCode = summary.byCode;
          final filteredProvinces = summary.provinces.where((p) {
            if (_selectedRegion != 'ALL' && p.region != _selectedRegion) {
              return false;
            }
            return p.totalProducts > 0;
          }).toList()
            ..sort((a, b) => b.totalProducts.compareTo(a.totalProducts));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // 1. Nationwide KPI summary strip
              SurfaceCard(
                padding: const EdgeInsets.all(14),
                color: AppColors.brandPrimaryTint,
                borderColor: AppColors.brandPrimarySoft,
                child: Row(
                  children: [
                    _MapKpiItem(
                      value: '${summary.totals.totalProducts}',
                      label: 'Đặc sản OCOP',
                    ),
                    _MapKpiItem(
                      value: '${summary.totals.totalShops}',
                      label: 'Gian hàng',
                    ),
                    _MapKpiItem(
                      value: '${summary.totals.coveredProvinces}/34',
                      label: 'Tỉnh/Thành',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Region & OCOP Star filters
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const <(String, String)>[
                      ('ALL', 'Toàn quốc'),
                      ('NORTH', 'Miền Bắc'),
                      ('CENTRAL', 'Miền Trung'),
                      ('SOUTH', 'Miền Nam'),
                    ]) ...[
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _selectedRegion == entry.$1,
                        onSelected: (_) =>
                            setState(() => _selectedRegion = entry.$1),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const <(int?, String)>[
                      (null, 'Mọi hạng sao'),
                      (5, 'OCOP 5★'),
                      (4, 'OCOP 4★'),
                      (3, 'OCOP 3★'),
                    ]) ...[
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _selectedStar == entry.$1,
                        onSelected: (_) =>
                            setState(() => _selectedStar = entry.$1),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. Interactive Choropleth Map Canvas
              SurfaceCard(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.touch_app_outlined,
                          size: 15,
                          color: AppColors.brandPrimary,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Chạm vào tỉnh/thành để xem gian hàng và đặc sản • Chụm tay để phóng to',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AspectRatio(
                      aspectRatio: kVietnamMapWidth / kVietnamMapHeight,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          color: const Color(0xFFEFF6FA),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final scaleX =
                                  constraints.maxWidth / kVietnamMapWidth;
                              final scaleY =
                                  constraints.maxHeight / kVietnamMapHeight;
                              return InteractiveViewer(
                                minScale: 1.0,
                                maxScale: 3.5,
                                child: GestureDetector(
                                  onTapUp: (details) {
                                    final mapPoint = Offset(
                                      details.localPosition.dx / scaleX,
                                      details.localPosition.dy / scaleY,
                                    );
                                    for (final shape
                                        in kVietnamProvinceShapes) {
                                      final path = _cachedPaths[shape.code]!;
                                      if (path.contains(mapPoint)) {
                                        _selectProvince(
                                          shape,
                                          statsByCode[shape.code],
                                        );
                                        return;
                                      }
                                    }
                                    for (final arch in kVietnamArchipelagos) {
                                      final dist = (mapPoint -
                                              Offset(arch.cx, arch.cy))
                                          .distance;
                                      if (dist <= 30) {
                                        final parent = kVietnamProvinceShapes
                                            .firstWhere(
                                          (s) => s.code == arch.provinceCode,
                                          orElse: () =>
                                              kVietnamProvinceShapes.first,
                                        );
                                        _selectProvince(
                                          parent,
                                          statsByCode[parent.code],
                                        );
                                        return;
                                      }
                                    }
                                  },
                                  child: CustomPaint(
                                    size: Size(
                                      constraints.maxWidth,
                                      constraints.maxHeight,
                                    ),
                                    painter: _VietnamOcopMapPainter(
                                      paths: _cachedPaths,
                                      statsByCode: statsByCode,
                                      selectedRegion: _selectedRegion,
                                      selectedCode: _selectedProvinceCode,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _LegendDot(
                          color: Color(0xFFE2EBE5),
                          label: 'Chưa có SP',
                        ),
                        SizedBox(width: 12),
                        _LegendDot(
                          color: Color(0xFFA7D7B8),
                          label: '1–2 SP',
                        ),
                        SizedBox(width: 12),
                        _LegendDot(
                          color: Color(0xFF4FA872),
                          label: '3–5 SP',
                        ),
                        SizedBox(width: 12),
                        _LegendDot(
                          color: AppColors.brandPrimary,
                          label: '6+ SP',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 4. Ranked provinces quick-select list
              AppSectionHeader(
                title: 'Tỉnh/Thành nổi bật (${filteredProvinces.length})',
                subtitle: 'Chạm để xem chi tiết đặc sản và gian hàng',
              ),
              const SizedBox(height: 10),
              if (filteredProvinces.isEmpty)
                const SurfaceCard(
                  child: Text(
                    'Chưa có sản phẩm OCOP phù hợp với bộ lọc vùng miền / hạng sao hiện tại.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: filteredProvinces.map((prov) {
                    final shape = kVietnamProvinceShapes.firstWhere(
                      (s) => s.code == prov.code,
                      orElse: () => kVietnamProvinceShapes.first,
                    );
                    final isSelected = _selectedProvinceCode == prov.code;
                    return ActionChip(
                      backgroundColor: isSelected
                          ? AppColors.brandPrimarySoft
                          : AppColors.surfaceCard,
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.brandPrimary
                            : AppColors.borderSubtle,
                      ),
                      avatar: CircleAvatar(
                        backgroundColor: AppColors.brandPrimary,
                        child: Text(
                          '${prov.totalProducts}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      label: Text(
                        prov.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                      onPressed: () => _selectProvince(shape, prov),
                    );
                  }).toList(),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _VietnamOcopMapPainter extends CustomPainter {
  _VietnamOcopMapPainter({
    required this.paths,
    required this.statsByCode,
    required this.selectedRegion,
    required this.selectedCode,
  });

  final Map<String, ui.Path> paths;
  final Map<String, OcopMapProvinceSummaryModel> statsByCode;
  final String selectedRegion;
  final String? selectedCode;

  Color _fillColorFor(VietnamProvinceShape shape, int count) {
    final dimmed = selectedRegion != 'ALL' && shape.region != selectedRegion;
    Color base;
    if (count >= 6) {
      base = AppColors.brandPrimary;
    } else if (count >= 3) {
      base = const Color(0xFF4FA872);
    } else if (count >= 1) {
      base = const Color(0xFFA7D7B8);
    } else {
      base = const Color(0xFFE2EBE5);
    }
    return dimmed ? base.withValues(alpha: 0.25) : base;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / kVietnamMapWidth;
    final scaleY = size.height / kVietnamMapHeight;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 1.1;
    final selectedBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.brandGoldDark
      ..strokeWidth = 2.4;

    for (final shape in kVietnamProvinceShapes) {
      final path = paths[shape.code]!;
      final count = statsByCode[shape.code]?.totalProducts ?? 0;
      fillPaint.color = _fillColorFor(shape, count);
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(
        path,
        selectedCode == shape.code ? selectedBorderPaint : borderPaint,
      );
    }

    // Draw compact product count dots on provinces with OCOP products
    for (final shape in kVietnamProvinceShapes) {
      final count = statsByCode[shape.code]?.totalProducts ?? 0;
      if (count <= 0) {
        continue;
      }
      if (selectedRegion != 'ALL' && shape.region != selectedRegion) {
        continue;
      }
      final center = Offset(shape.cx, shape.cy);
      canvas.drawCircle(
        center,
        8.5,
        Paint()..color = AppColors.brandGoldCta,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: count > 99 ? '99' : '$count',
          style: const TextStyle(
            color: AppColors.brandGoldCtaText,
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        center - Offset(tp.width / 2, tp.height / 2),
      );
    }

    // Draw Hoang Sa & Truong Sa archipelago sovereignty markers
    for (final arch in kVietnamArchipelagos) {
      final center = Offset(arch.cx, arch.cy);
      canvas.drawCircle(
        center,
        4.5,
        Paint()..color = AppColors.brandPrimary,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '${arch.label}\n${arch.subLabel}',
          style: const TextStyle(
            color: AppColors.brandPrimaryDeep,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 120);
      tp.paint(
        canvas,
        Offset(center.dx - tp.width / 2, center.dy + 7),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VietnamOcopMapPainter oldDelegate) {
    return oldDelegate.statsByCode != statsByCode ||
        oldDelegate.selectedRegion != selectedRegion ||
        oldDelegate.selectedCode != selectedCode;
  }
}

class _ProvinceDetailSheet extends ConsumerWidget {
  const _ProvinceDetailSheet({
    required this.shape,
    required this.stats,
    required this.selectedStar,
    required this.scrollController,
    required this.onExploreAll,
  });

  final VietnamProvinceShape shape;
  final OcopMapProvinceSummaryModel? stats;
  final int? selectedStar;
  final ScrollController scrollController;
  final VoidCallback onExploreAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsProvider = provincePreviewProductsProvider(
      ProvincePreviewKey(provinceCode: shape.code, ocopStar: selectedStar),
    );
    final productsAsync = ref.watch(productsProvider);

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shape.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${stats?.regionLabel ?? ''} • ${stats?.totalProducts ?? 0} đặc sản OCOP • ${stats?.totalShops ?? 0} gian hàng',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              children: [
                if (stats != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: _StarCountChip(
                          label: '5★ Quốc gia',
                          count: stats!.star5Count,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StarCountChip(
                          label: '4★ Tỉnh',
                          count: stats!.star4Count,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StarCountChip(
                          label: '3★ Địa phương',
                          count: stats!.star3Count,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (stats != null && stats!.featuredShops.isNotEmpty) ...[
                  const Text(
                    'Gian hàng tiêu biểu',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: stats!.featuredShops.map((shop) {
                      return ActionChip(
                        avatar: CircleAvatar(
                          backgroundColor: AppColors.brandPrimarySoft,
                          backgroundImage: shop.logoUrl != null &&
                                  shop.logoUrl!.isNotEmpty
                              ? CachedNetworkImageProvider(shop.logoUrl!)
                              : null,
                          child: shop.logoUrl == null || shop.logoUrl!.isEmpty
                              ? const Icon(
                                  Icons.storefront_rounded,
                                  size: 14,
                                  color: AppColors.brandPrimary,
                                )
                              : null,
                        ),
                        label: Text(
                          shop.name,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          context.push('/shops/${shop.id}');
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'Đặc sản OCOP nổi bật',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                productsAsync.when(
                  skipLoadingOnRefresh: false,
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (_, __) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Không thể tải danh sách đặc sản của tỉnh này.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      TextButton(
                        onPressed: () => ref.invalidate(productsProvider),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                  data: (products) {
                    if (products.isEmpty) {
                      return const Text(
                        'Hiện chưa có sản phẩm OCOP mở bán tại tỉnh/thành này.',
                        style: TextStyle(color: AppColors.textSecondary),
                      );
                    }
                    return Column(
                      children: products.map((p) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SurfaceCard(
                            padding: const EdgeInsets.all(10),
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).pop();
                                context.push('/products/${p.id}');
                              },
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: p.mediaUrls.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: p.mediaUrls.first,
                                            width: 56,
                                            height: 56,
                                            fit: BoxFit.cover,
                                          )
                                        : Container(
                                            width: 56,
                                            height: 56,
                                            color: AppColors.brandPrimaryTint,
                                            child: const Icon(
                                              Icons.eco_rounded,
                                              color: AppColors.brandPrimary,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            OcopStarBadge(stars: p.ocopStar),
                                            const SizedBox(width: 8),
                                            Text(
                                              AppFormatters.formatVnd(
                                                p.minPrice,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                                color: AppColors.priceRed,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: onExploreAll,
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: Text('Xem tất cả đặc sản ${shape.name}'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapKpiItem extends StatelessWidget {
  const _MapKpiItem({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.brandPrimaryDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _StarCountChip extends StatelessWidget {
  const _StarCountChip({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceCanvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.brandGoldDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
