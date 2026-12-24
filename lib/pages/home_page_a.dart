// lib/pages/home_page_a.dart
//
// Home screen, Option A "Boutique": matches ktexstore.com.
// Promo strip, chocolate app bar, Winter Sale banner, Alpha / Aura / Kids / Sale
// pills and a 2-column product grid. Uses the same ApiService, ProductDetailPage
// and CategoryDetailPage as the old HomePage, which is left untouched.
import 'package:flutter/material.dart';
import 'package:ktex_home/core/app_colors.dart';
import 'package:ktex_home/models/cart_model.dart';
import 'package:ktex_home/models/models.dart';
import 'package:ktex_home/pages/category_detail_page.dart';
import 'package:ktex_home/pages/product_detail_page.dart';
import 'package:ktex_home/services/api_service.dart';
import 'package:ktex_home/widgets/ktex_ui.dart';

class HomePageA extends StatefulWidget {
  final VoidCallback? onCartTap;
  final VoidCallback? onProfileTap;

  const HomePageA({super.key, this.onCartTap, this.onProfileTap});

  @override
  State<HomePageA> createState() => _HomePageAState();
}

class _HomePageAState extends State<HomePageA> with AutomaticKeepAliveClientMixin {
  // Pill label -> website page type sent to the API
  static const _brands = ['Alpha', 'Aura', 'Kids', 'Sale'];
  static const _pageTypes = ['Men', 'Women', 'Kids', 'Sale'];
  static const _subtitles = ['Men', 'Women', 'Boys & girls', 'Deals'];

  List<Product> _newArrivals = [];
  List<Product> _bestSellers = [];
  List<Product> _sale = [];
  List<Product> _brandProducts = [];

  int _selectedBrand = -1; // -1 = none: grid shows New Arrivals
  bool _loading = true;
  bool _loadingBrand = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = ApiService.instance;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        api.fetchNewArrivals(),
        api.fetchBestSellers(),
        api.fetchFlashSale(),
      ]);
      if (!mounted) return;
      setState(() {
        _newArrivals = results[0];
        _bestSellers = results[1];
        _sale = results[2];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load products. Pull down to try again.';
      });
    }
  }

  Future<void> _selectBrand(int index) async {
    if (index == _selectedBrand) {
      setState(() => _selectedBrand = -1); // tap again = back to New Arrivals
      return;
    }
    setState(() {
      _selectedBrand = index;
      _loadingBrand = true;
      _brandProducts = [];
    });
    try {
      final items = _pageTypes[index] == 'Sale'
          ? (_sale.isNotEmpty ? _sale : await ApiService.instance.fetchFlashSale())
          : await ApiService.instance.fetchProducts(category: _pageTypes[index], limit: 40);
      if (!mounted || _selectedBrand != index) return;
      setState(() {
        _brandProducts = items;
        _loadingBrand = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBrand = false);
    }
  }

  void _openProduct(Product p) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductDetailPage(product: p)),
    );
  }

  void _openList(String title, List<Product> products, IconData icon) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoryDetailPage(title: title, icon: icon, products: products),
      ),
    );
  }

  List<Product> get _allLoaded {
    final seen = <String>{};
    return [..._newArrivals, ..._bestSellers, ..._sale]
        .where((p) => seen.add(p.id))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cartCount = CartScope.of(context).totalItemCount;

    final gridTitle = _selectedBrand < 0 ? 'New' : _brands[_selectedBrand];
    final gridItalic = _selectedBrand < 0 ? 'Arrivals' : _subtitles[_selectedBrand];
    final gridProducts = _selectedBrand < 0 ? _newArrivals : _brandProducts;
    final gridLoading = _selectedBrand < 0 ? _loading : _loadingBrand;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // Status bar sits on the promo strip colour
          Container(color: AppColors.sand, height: MediaQuery.of(context).padding.top),
          const KtexPromoStrip(),
          MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: KtexAppBar(
              onSearch: () => _openList('All products', _allLoaded, Icons.search),
              onCart: widget.onCartTap,
              onProfile: widget.onProfileTap,
              cartCount: cartCount,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.goldDark,
              onRefresh: _load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        KtexSaleBanner(
                          onTap: () => _openList('Sale', _sale, Icons.local_offer_outlined),
                        ),
                        const SizedBox(height: 16),
                        KtexBrandChips(
                          labels: _brands,
                          selectedIndex: _selectedBrand,
                          onSelected: _selectBrand,
                        ),
                        const SizedBox(height: 12),
                        KtexSectionHeader(
                          title: gridTitle,
                          italic: gridItalic,
                          onViewAll: gridProducts.isEmpty
                              ? null
                              : () => _openList('$gridTitle $gridItalic', gridProducts, Icons.grid_view),
                        ),
                        const SizedBox(height: 8),
                      ]),
                    ),
                  ),
                  if (gridLoading)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    )
                  else if (_error != null && gridProducts.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                            const SizedBox(height: 12),
                            OutlinedButton(onPressed: _load, child: const Text('TRY AGAIN')),
                          ],
                        ),
                      ),
                    )
                  else if (gridProducts.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text('No products here yet.', style: TextStyle(color: AppColors.muted)),
                        ),
                      ),
                    )
                  else
                    _productGrid(gridProducts.take(8).toList()),
                  if (!_loading && _bestSellers.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: KtexSectionHeader(
                          title: 'Best',
                          italic: 'Sellers',
                          onViewAll: () => _openList('Best Sellers', _bestSellers, Icons.star_outline),
                        ),
                      ),
                    ),
                    _productGrid(_bestSellers.take(4).toList()),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productGrid(List<Product> products) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent: 222,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final p = products[i];
            return KtexProductCard(
              name: p.name,
              imageUrl: p.imageUrl,
              price: p.price,
              comparePrice: p.originalPrice,
              imageHeight: 158,
              onTap: () => _openProduct(p),
            );
          },
          childCount: products.length,
        ),
      ),
    );
  }
}
