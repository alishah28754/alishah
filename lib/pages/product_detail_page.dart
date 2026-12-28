import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ktex_home/core/app_colors.dart';
import 'package:ktex_home/core/brand_pattern.dart';
import 'package:ktex_home/models/cart_model.dart';
import 'package:ktex_home/models/favourites_model.dart';
import 'package:ktex_home/models/models.dart';
import 'package:ktex_home/screens/buy_now_screen.dart';
import 'package:ktex_home/config/environment.dart';
import 'package:ktex_home/services/api_service.dart';
import 'package:ktex_home/widgets/widgets.dart';
import 'package:ktex_home/widgets/ktex_ui.dart';

class ProductDetailPage extends StatefulWidget {
  final Product product;

  const ProductDetailPage({
    super.key,
    required this.product,
  });

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  String _selectedSize = ''; // customer must pick one
  String? _selectedColor;
  int _quantity = 1;
  bool _isFavourite = false;

  // Filled from the website backend (GET /api/products/:id).
  // Fallback list is used until it loads, or if the product has no sizes.
  List<String> _availableSizes = ['S', 'M', 'L', 'XL', 'XXL'];
  Set<String> _soldOutSizes = {};
  // Raw size entries from the backend ({size, stock, color}) and product stock,
  // used to work out stock per colour exactly like the website.
  List<Map> _sizeEntries = [];
  int? _productStock;
  List<_ColorOption> _colors = [];

  // Full product from GET /api/products/:id (description, care, pieces, FAQs…
  // edited in the website admin) and store-wide defaults from GET /api/settings.
  // Both stay null if the request fails; the page then shows built-in defaults.
  Map<String, dynamic>? _details;
  Map<String, dynamic>? _settings;

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _applyVariants(widget.product.metadata);
    _loadVariants();
    _loadSettings();
  }

  /// Fetch real sizes / colours and page content for this product.
  Future<void> _loadVariants() async {
    try {
      final data = await ApiService.instance.get('/products/${widget.product.id}');
      if (!mounted || data is! Map<String, dynamic>) return;
      setState(() {
        _details = data;
        _applyVariants(data);
      });
    } catch (_) {
      // Keep the fallback sizes if the request fails.
    }
  }

  Future<void> _loadSettings() async {
    try {
      final data = await ApiService.instance.get('/settings');
      if (!mounted || data is! Map<String, dynamic>) return;
      setState(() => _settings = data);
    } catch (_) {
      // Built-in defaults are used.
    }
  }

  // ── Admin content helpers ──────────────────────────────────────────────
  static String _str(dynamic v) => v == null ? '' : v.toString().trim();

  static List<Map<String, dynamic>> _maps(dynamic v) => v is List
      ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
      : <Map<String, dynamic>>[];

  static List<String> _strings(dynamic v) => v is List
      ? v.map(_str).where((e) => e.isNotEmpty).toList()
      : <String>[];

  /// Product's own Shipping/Returns text, or null to use the store default.
  static String? _ownText(dynamic o) {
    if (o is Map && o['useDefault'] == false && _str(o['text']).isNotEmpty) {
      return _str(o['text']);
    }
    return null;
  }

  static const String _defaultDescription =
      'Crafted from premium-quality fabric for unmatched comfort and breathability. Featuring a tailored fit and signature reinforced stitching for lasting durability.';

  String get _description {
    final d = _str(_details?['description']);
    if (d.isEmpty || d == 'Product description') return _defaultDescription;
    return d;
  }

  // Same defaults as the website (src/lib/storeDefaults.js).
  static const List<Map<String, String>> _defaultCare = [
    {'title': 'Machine Wash', 'text': 'Cold wash with similar colors'},
    {'title': 'Detergent', 'text': 'Mild detergent, avoid bleach'},
    {'title': 'Drying', 'text': 'Tumble dry low or air dry'},
    {'title': 'Ironing', 'text': 'Medium heat, avoid prints'},
    {'title': 'Do Not', 'text': 'Dry clean or use fabric softener'},
    {'title': 'Storage', 'text': 'Fold neatly, avoid wire hangers'},
  ];
  static const String _defaultShipping =
      'FREE delivery on orders above Rs. 10,000. Below that, delivery is Rs. 300. Dispatched within 24–48h, delivered in 2–4 working days.';
  static const String _defaultReturnsTitle = '7-Day Easy Exchange Policy';
  static const String _defaultReturnsText =
      '7-Day Easy Exchange — size or colour exchange on unused items with tags within 7 days. Cash refunds are not offered.';
  static const List<String> _defaultReturnsPoints = [
    'Exchange request must be initiated within 7 days of delivery',
    'Items must be unused, unwashed, and have original tags attached',
    'Exchange is valid for size or colour changes only',
    'Customer pays delivery charges for exchange shipment',
    'Cash refunds are not offered',
  ];
  static const List<Map<String, String>> _defaultFaqs = [
    {'q': 'Can I exchange my order?', 'a': 'Yes! Exchanges are accepted for size or color changes within 7 days of delivery. Item must be unused with original tags. Customer pays delivery charges for exchange. Cash refunds are not offered.'},
    {'q': 'How long does delivery take?', 'a': 'Orders are processed within 24 hours. Delivery takes 1-2 days within Rawalpindi/Islamabad, 2-4 days to major cities, and 4-7 days to remote areas.'},
    {'q': 'Is Cash on Delivery available?', 'a': 'Yes, COD is available nationwide. COD delivery is Rs. 300, and FREE on orders above Rs. 10,000.'},
  ];

  List<Map<String, dynamic>> get _careTiles {
    final own = _maps(_details?['care']).where((c) => _str(c['title']).isNotEmpty).toList();
    if (own.isNotEmpty) return own;
    final store = _maps(_settings?['care']).where((c) => _str(c['title']).isNotEmpty).toList();
    if (store.isNotEmpty) return store;
    return _defaultCare.map((c) => Map<String, dynamic>.from(c)).toList();
  }

  void _applyVariants(Map<String, dynamic>? data) {
    if (data == null) return;
    final sizes = data['sizes'];
    if (sizes is List) _sizeEntries = sizes.whereType<Map>().toList();
    final ps = data['stock'];
    if (ps is num) _productStock = ps.toInt();
    if (ps is String) _productStock = int.tryParse(ps);
    if (sizes is List && sizes.isNotEmpty) {
      final names = <String>[];
      final soldOut = <String>{};
      for (final s in sizes) {
        final name = (s is Map ? s['size'] : s)?.toString() ?? '';
        if (name.isEmpty || names.contains(name)) continue;
        names.add(name);
        final stock = s is Map ? s['stock'] : null;
        if (stock is num && stock <= 0) soldOut.add(name);
      }
      if (names.isNotEmpty) {
        _availableSizes = names;
        _soldOutSizes = soldOut;
        if (!_availableSizes.contains(_selectedSize)) _selectedSize = '';
      }
    }
    final colors = data['colors'];
    if (colors is List && colors.isNotEmpty) {
      _colors = colors
          .whereType<Map>()
          .map((c) => _ColorOption(
                (c['name'] ?? '').toString(),
                _parseHex((c['hexCode'] ?? c['hex'] ?? '').toString()),
                _imageUrls(c['images']),
                (c['hexCode'] ?? c['hex'] ?? '').toString(),
              ))
          .where((c) => c.name.isNotEmpty)
          .toList();
      if (_colors.length == 1) _selectedColor = _colors.first.name;
    }
  }

  /// Photo URLs of one colour, same as the website: each entry is a string
  /// or {url: ...}; relative /uploads paths are served by the backend.
  static List<String> _imageUrls(dynamic list) {
    if (list is! List) return const [];
    final apiRoot = Environment.apiBaseUrl.replaceFirst(RegExp(r'/api$'), '');
    return list
        .map((e) => (e is Map ? e['url'] : e)?.toString().trim() ?? '')
        .where((u) => u.isNotEmpty)
        .map((u) => u.startsWith('http') ? u : '$apiRoot${u.startsWith('/') ? u : '/$u'}')
        .toList();
  }

  /// Colour shown on the page: the picked one, else the first (website does the same).
  _ColorOption? get _activeColor {
    if (_colors.isEmpty) return null;
    return _colors.firstWhere((c) => c.name == _selectedColor, orElse: () => _colors.first);
  }

  /// Photos for the active colour; falls back to the product's main photo.
  List<String> get _galleryImages {
    final own = _activeColor?.images ?? const <String>[];
    return own.isNotEmpty ? own : [widget.product.imageUrl];
  }

  int _imageIndex = 0;
  final PageController _galleryController = PageController();

  String get _activeImage =>
      _galleryImages[_imageIndex.clamp(0, _galleryImages.length - 1)];

  /// Trousers, shorts, cargo, denim… (same keyword rule as the website).
  bool get _isBottom {
    final m = widget.product.metadata ?? const {};
    final text = [
      widget.product.name,
      widget.product.category,
      m['subCategory'],
      m['category'],
      m['mainCategory'],
      m['slug'],
    ].where((e) => e != null).join(' ').toLowerCase();
    const tops = ['shirt', 'polo', 'tee', 'hoodie', 'jacket', 'sweater', 'sweatshirt',
      'kurta', 'upper', 'blazer', 'coat', 'vest', 'henley', 'sleeve'];
    if (tops.any(text.contains)) return false;
    const bottoms = ['trouser', 'pant', 'jean', 'short', 'cargo', 'denim', 'jogger',
      'sweatpant', 'chino', 'boxer', 'pajama', 'pyjama', 'tights', 'legging', 'capri', 'bottom'];
    return bottoms.any(text.contains);
  }

  /// Stock of [size] in the colour on screen. Mirrors computeSizeStock() on
  /// ktexstore.com so app and website always agree on what is sold out:
  /// 1) per-size stock saved with the colour ("#hex|S:5_M:0" or "#hex|5_0_3"),
  /// 2) a size entry for that colour, 3) a size entry (single-colour products),
  /// 4) the product's total stock.
  int _stockFor(String size) {
    const bToL = {'30': 'S', '32': 'M', '34': 'L', '36': 'XL', '38': 'XXL'};
    final sz = size.toUpperCase().trim();
    final bottom = _isBottom;
    final colour = _activeColor;

    final raw = colour?.rawHex ?? '';
    if (raw.contains('|')) {
      final parts = raw.split('|')[1].split('_');
      final kv = <String, int>{};
      for (final p in parts) {
        if (!p.contains(':')) continue;
        final i = p.indexOf(':');
        kv[p.substring(0, i).toUpperCase().trim()] =
            (int.tryParse(p.substring(i + 1).trim()) ?? 0).clamp(0, 1 << 30);
      }
      if (kv.isNotEmpty) {
        if (kv.containsKey(sz)) return kv[sz]!;
        if (bottom && bToL[sz] != null && kv.containsKey(bToL[sz])) return kv[bToL[sz]]!;
      } else {
        const topIdx = {'S': 0, 'M': 1, 'L': 2, 'XL': 3, 'XXL': 4};
        const botIdx = {'30': 0, '32': 1, '34': 2, '36': 3, '38': 4};
        final idx = (bottom ? botIdx : topIdx)[sz];
        if (idx != null && idx < parts.length) {
          return (int.tryParse(parts[idx].trim()) ?? 0).clamp(0, 1 << 30);
        }
      }
    }

    if (_sizeEntries.isNotEmpty) {
      final legacy = bottom ? (bToL[sz] ?? sz) : sz;
      bool match(dynamic v) {
        final t = (v ?? '').toString().toUpperCase().trim();
        return t == sz || (bottom && t == legacy);
      }
      final hasColourSizes =
          _sizeEntries.any((e) => (e['color'] ?? '').toString().trim().isNotEmpty);
      Map? entry;
      final active = colour?.name.trim().toLowerCase() ?? '';
      if (active.isNotEmpty) {
        for (final e in _sizeEntries) {
          if (match(e['size']) && (e['color'] ?? '').toString().trim().toLowerCase() == active) {
            entry = e;
            break;
          }
        }
      }
      if (entry == null && !hasColourSizes) {
        final primary = _colors.isNotEmpty ? _colors.first.name.trim().toLowerCase() : '';
        if (primary.isEmpty || active == primary) {
          for (final e in _sizeEntries) {
            if (match(e['size'])) {
              entry = e;
              break;
            }
          }
        }
      }
      if (entry != null && entry['stock'] != null) {
        final st = entry['stock'];
        return st is num ? st.toInt() : (int.tryParse(st.toString()) ?? 0);
      }
      return 1; // no data for this size: let it be ordered (website does the same)
    }
    return _productStock ?? 1;
  }

  bool _isSoldOut(String size) => !_isUnstitched && _stockFor(size) <= 0;

  static Color? _parseHex(String hex) {
    // Two-tone colours are stored as "#AAAAAA|#BBBBBB": use the first.
    var h = hex.split('|').first.replaceAll('#', '').trim();
    if (h.length == 6) h = 'FF$h';
    final v = int.tryParse(h, radix: 16);
    return v == null ? null : Color(v);
  }

  /// Unstitched fabric (suit ka kapra): size ki zaroorat nahi. Size buttons dikhte hain
  /// magar select nahi hote, aur order mein size "Unstitched" jata hai (website jaisa).
  bool get _isUnstitched {
    final m = widget.product.metadata ?? const {};
    final text = [
      widget.product.name,
      widget.product.category,
      m['slug'],
      m['subCategory'],
    ].where((e) => e != null).join(' ');
    return RegExp(r'un[\s-]*stit?ch', caseSensitive: false).hasMatch(text);
  }

  /// Size that goes into the cart / order.
  String get _orderSize => _isUnstitched ? 'Unstitched' : _selectedSize;

  /// Returns an error message if size/colour still need choosing.
  String? _variantError() {
    if (!_isUnstitched && _availableSizes.isNotEmpty && _selectedSize.isEmpty) {
      return 'Please select a size';
    }
    if (_colors.isNotEmpty && _selectedColor == null) {
      return 'Please select a colour';
    }
    if (!_isUnstitched && _selectedSize.isNotEmpty && _isSoldOut(_selectedSize)) {
      return 'Size $_selectedSize is sold out in this colour';
    }
    return null;
  }

  String get _variantLabel => [
        if (_isUnstitched) _orderSize else if (_selectedSize.isNotEmpty) _selectedSize.toUpperCase(),
        if (_selectedColor != null) _selectedColor!,
      ].join(', ');

  /// Cart line id: "<productId>-<size>|<colour>" — read by ApiService.createOrder.
  String get _cartLineId =>
      '${widget.product.id}-$_orderSize${_selectedColor != null ? '|$_selectedColor' : ''}';

  String get _cartLineName => _variantLabel.isEmpty
      ? widget.product.name
      : '${widget.product.name} ($_variantLabel)';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkFavouriteStatus();
  }

  void _checkFavouriteStatus() {
    try {
      final favourites = FavouritesScope.of(context);
      final isFav = favourites.isFavourite(widget.product.id);
      if (_isFavourite != isFav) {
        setState(() {
          _isFavourite = isFav;
        });
      }
    } catch (e) {
      // FavouritesScope might not be available yet
    }
  }

  void _showSnack(String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: kFont,
            color: Colors.white,
          ),
        ),
        backgroundColor: isDark ? const Color(0xFF1A1A1A) : Colors.black,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: EdgeInsets.only(
          bottom: 80 + bottomInset,
          left: 16,
          right: 16,
        ),
      ),
    );
  }

  void _showSizeGuide() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1A1A1A) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.primary;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    showModalBottomSheet(
      context: context,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.8,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: mutedColor.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Size Guide',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      fontFamily: kFont,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Find your perfect fit with our size guide',
                    style: TextStyle(
                      fontSize: 14,
                      fontFamily: kFont,
                      color: mutedColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Size Table
                          _buildSizeTable(textColor, mutedColor, isDark),
                          const SizedBox(height: 24),

                          // How to Measure
                          Text(
                            'How to Measure',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              fontFamily: kFont,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildMeasurementGuide(textColor, mutedColor),
                          const SizedBox(height: 20),

                          // Tips
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.gold.withOpacity(0.2),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.tips_and_updates_rounded,
                                      color: AppColors.goldDark,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      'Tips for Best Fit',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: kFont,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _buildTipItem('• Measure yourself wearing lightweight clothing', mutedColor),
                                _buildTipItem('• Keep the tape measure snug, not tight', mutedColor),
                                _buildTipItem('• Compare your measurements with the size chart', mutedColor),
                                _buildTipItem('• If between sizes, choose the larger size for comfort', mutedColor),
                              ],
                            ),
                          ),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSizeTable(Color textColor, Color mutedColor, bool isDark) {
    final tableData = [
      ['Size', 'Chest (in)', 'Waist (in)', 'Hip (in)'],
      ['S', '34-36', '28-30', '34-36'],
      ['M', '38-40', '32-34', '38-40'],
      ['L', '42-44', '36-38', '42-44'],
      ['XL', '46-48', '40-42', '46-48'],
      ['XXL', '50-52', '44-46', '50-52'],
    ];

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.1) : AppColors.outlineVariant.withOpacity(0.2),
        ),
      ),
      child: Column(
        children: [
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: tableData[0].map((header) {
                return Expanded(
                  flex: header == 'Size' ? 1 : 1,
                  child: Text(
                    header,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFamily: kFont,
                      color: Colors.black,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          // Table Rows
          ...tableData.skip(1).map((row) {
            final isSelected = row[0] == _selectedSize;
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.gold.withOpacity(0.15)
                    : Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: isDark
                        ? Colors.white.withOpacity(0.05)
                        : AppColors.outlineVariant.withOpacity(0.1),
                  ),
                ),
              ),
              child: Row(
                children: row.asMap().entries.map((entry) {
                  final isSize = entry.key == 0;
                  return Expanded(
                    flex: 1,
                    child: Text(
                      entry.value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isSize ? 14 : 13,
                        fontWeight: isSize ? FontWeight.w700 : FontWeight.w400,
                        fontFamily: kFont,
                        color: isSelected ? AppColors.goldDark : textColor,
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMeasurementGuide(Color textColor, Color mutedColor) {
    final guideData = [
      {
        'icon': Icons.straighten_rounded,
        'title': 'Chest',
        'description': 'Measure around the fullest part of your chest, keeping the tape horizontal.',
      },
      {
        'icon': Icons.accessibility_new_rounded,
        'title': 'Waist',
        'description': 'Measure around your natural waistline, typically just above your belly button.',
      },
      {
        'icon': Icons.circle_rounded,
        'title': 'Hip',
        'description': 'Measure around the fullest part of your hips, keeping the tape horizontal.',
      },
    ];

    return Column(
      children: guideData.map((guide) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.gold.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  guide['icon'] as IconData,
                  color: AppColors.goldDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guide['title'] as String,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFamily: kFont,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      guide['description'] as String,
                      style: TextStyle(
                        fontSize: 13,
                        fontFamily: kFont,
                        color: mutedColor,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTipItem(String text, Color mutedColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontFamily: kFont,
          color: mutedColor,
          height: 1.6,
        ),
      ),
    );
  }

  void _navigateToBuyNow() {
    final error = _variantError();
    if (error != null) {
      _showSnack(error);
      return;
    }
    // Buy Now skips the cart: the chosen size/colour travel in the id and name.
    final p = widget.product;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BuyNowScreen(
          product: Product(
            id: _cartLineId,
            name: _cartLineName,
            imageUrl: _activeImage,
            price: p.price,
            originalPrice: p.originalPrice,
            discountPercent: p.discountPercent,
            stock: p.stock,
            isPremium: p.isPremium,
            category: p.category,
            metadata: p.metadata,
          ),
          initialQuantity: _quantity,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final favourites = FavouritesScope.of(context);
    final isFav = favourites.isFavourite(widget.product.id);
    if (_isFavourite != isFav) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _isFavourite = isFav;
          });
        }
      });
    }

    final product = widget.product;
    final cart = CartScope.of(context);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = Theme.of(context).colorScheme.background;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).colorScheme.surface;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          if (isDark)
            const Positioned.fill(
              child: IgnorePointer(child: BrandPatternBackground()),
            ),
          SafeArea(
            top: false,
            child: Column(
              children: [
                _buildAppBar(textColor, cardColor, isDark),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Product Image with Zoom
                        _buildProductImageWithZoom(isDark),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Product Name
                              Text(
                                product.name,
                                style: TextStyle(
                                  fontSize: 26,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: kSerifFont,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Price Section (website style: price, struck-out price, SAVE badge)
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  KtexPrice(
                                    price: product.price,
                                    comparePrice: product.originalPrice,
                                    fontSize: 24,
                                    serif: true,
                                  ),
                                  if (product.originalPrice != null)
                                    KtexSaveBadge(
                                      price: product.price,
                                      comparePrice: product.originalPrice!,
                                    ),
                                ],
                              ),

                              const SizedBox(height: 10),

                              // Stock status
                              SoldStockRow(
                                soldLabel: product.soldLabel,
                                stock: product.stock,
                                fontSize: 13,
                                alignment: MainAxisAlignment.start,
                              ),

                              const SizedBox(height: 16),

                              // Description
                              Text(
                                _description,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: kFont,
                                  color: mutedColor,
                                  height: 1.6,
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Size Selection
                              Row(
                                children: [
                                  Text(
                                    'SIZE:',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      fontFamily: kFont,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _isUnstitched
                                        ? 'Unstitched (no size needed)'
                                        : (_selectedSize.isEmpty ? 'Select' : _selectedSize),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: kFont,
                                      color: textColor,
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: _showSizeGuide,
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      'Size Guide',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: kFont,
                                        color: AppColors.goldDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Size Chips
                              _buildSizeSelector(textColor, cardColor, isDark),
                              const SizedBox(height: 20),

                              // Colour swatches (from the website's product colours)
                              if (_colors.isNotEmpty) ...[
                                Text(
                                  _selectedColor == null
                                      ? 'Colour: Select'
                                      : 'Colour: $_selectedColor',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: kFont,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _buildColorSelector(textColor, cardColor, isDark),
                                const SizedBox(height: 20),
                              ],

                              // Quantity
                              Row(
                                children: [
                                  Text(
                                    'Qty:',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      fontFamily: kFont,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _buildQuantitySelector(textColor, cardColor, isDark),
                                  const Spacer(),
                                  // Wishlist Button
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      final favourites = FavouritesScope.of(context);
                                      favourites.toggleFavourite(widget.product);
                                      setState(() {
                                        _isFavourite = !_isFavourite;
                                      });
                                      final msg = _isFavourite
                                          ? 'Added to wishlist ❤️'
                                          : 'Removed from wishlist';
                                      _showSnack(msg);
                                    },
                                    child: Row(
                                      children: [
                                        Icon(
                                          _isFavourite
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          size: 22,
                                          color: _isFavourite
                                              ? AppColors.saleRed
                                              : mutedColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Wishlist',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontFamily: kFont,
                                            color: _isFavourite
                                                ? AppColors.saleRed
                                                : mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),

                              // Action Buttons
                              _buildActionButtons(cart, textColor, isDark),
                              const SizedBox(height: 12),
                              KtexDeliveryInfo(orderTotal: product.price * _quantity),
                              const SizedBox(height: 20),

                              // Category and Availability (from the product, not hard-coded)
                              Row(
                                children: [
                                  if ((product.category ?? '').trim().isNotEmpty) ...[
                                    Text(
                                      'Category:',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: kFont,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        product.category!.trim(),
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontFamily: kFont,
                                          color: mutedColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: product.stock > 0
                                            ? AppColors.success.withOpacity(0.35)
                                            : AppColors.saleRed.withOpacity(0.35),
                                      ),
                                    ),
                                    child: Text(
                                      product.stock > 0 ? 'In stock' : 'Out of stock',
                                      style: TextStyle(
                                        color: product.stock > 0 ? AppColors.success : AppColors.saleRed,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: kFont,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),

                              // Product Details Section
                              _buildProductDetails(textColor, cardColor, mutedColor, isDark),
                              const SizedBox(height: 20),

                              // Care Instructions Section
                              _buildCareInstructions(textColor, cardColor, mutedColor, isDark),
                              const SizedBox(height: 20),

                              // Custom sections, Shipping, Returns, FAQs
                              _buildMoreInfo(textColor, cardColor, mutedColor, isDark),
                              const SizedBox(height: 30),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(Color textColor, Color cardColor, bool isDark) {
    // Option A: chocolate bar with the K-TEX wordmark, like the website header
    final barColor = isDark ? const Color(0xFF1A1A1A) : AppColors.chocolate;
    const iconColor = AppColors.background;

    // light status-bar icons on the dark bar
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
      color: barColor,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: iconColor),
            ),
            const Expanded(
              child: Center(
                child: Text(
                  'K-TEX',
                  style: TextStyle(
                    fontFamily: kSerifFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 19,
                    letterSpacing: 3,
                    color: AppColors.card,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: _isFavourite ? 'Remove from wishlist' : 'Add to wishlist',
              onPressed: () {
                HapticFeedback.lightImpact();
                final favourites = FavouritesScope.of(context);
                favourites.toggleFavourite(widget.product);
                setState(() {
                  _isFavourite = !_isFavourite;
                });
                _showSnack(_isFavourite ? 'Added to wishlist ❤️' : 'Removed from wishlist');
              },
              icon: Icon(
                _isFavourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 24,
                color: _isFavourite ? AppColors.gold : iconColor,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildProductImageWithZoom(bool isDark) {
    final cardColor = isDark ? const Color(0xFF1A1A1A) : Colors.white;

    return GestureDetector(
      onTap: () {
        // Open image zoom
        _showImageZoom();
      },
      child: Container(
        height: 350,
        width: double.infinity,
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(24),
          ),
          boxShadow: isDark ? [] : [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Photos of the selected colour (swipe for more), like the website.
            SizedBox(
              width: double.infinity,
              height: 350,
              child: PageView.builder(
                key: ValueKey(_activeColor?.name ?? 'all'),
                controller: _galleryController,
                itemCount: _galleryImages.length,
                onPageChanged: (i) => setState(() => _imageIndex = i),
                itemBuilder: (_, i) => Image.network(
                  _galleryImages[i],
                  width: double.infinity,
                  height: 350,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: isDark ? Colors.grey[800] : AppColors.surfaceContainerHigh,
                    child: Icon(
                      Icons.image_outlined,
                      size: 64,
                      color: isDark ? Colors.white54 : AppColors.outline,
                    ),
                  ),
                ),
              ),
            ),
            if (_galleryImages.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_galleryImages.length, (i) {
                    final on = i == _imageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: on ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: on ? Colors.black87 : Colors.black26,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
              ),
            // Zoom icon overlay
            Positioned(
              bottom: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black.withOpacity(0.7) : Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.zoom_in_rounded,
                  size: 24,
                  color: isDark ? Colors.white : AppColors.primary,
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      isDark ? Colors.black.withOpacity(0.5) : Colors.black.withOpacity(0.1),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showImageZoom() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (context, animation, secondaryAnimation) {
          return GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Scaffold(
              backgroundColor: Colors.black.withOpacity(0.95),
              body: Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.network(
                    _activeImage,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey[800],
                      child: const Icon(
                        Icons.image_outlined,
                        size: 64,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
      ),
    );
  }

  Widget _buildSizeSelector(Color textColor, Color cardColor, bool isDark) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: _availableSizes.map((size) {
        // Unstitched: buttons sirf dikhane ke liye, tap nahi hote, koi selected nahi
        if (_isUnstitched) {
          return Opacity(
            opacity: 0.45,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant,
                ),
              ),
              child: Center(
                child: Text(
                  size,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    fontFamily: kFont,
                    color: textColor,
                  ),
                ),
              ),
            ),
          );
        }
        final isSelected = _selectedSize == size;
        final soldOut = _isSoldOut(size);
        return GestureDetector(
          onTap: () {
            if (soldOut) {
              _showSnack('Size $size is sold out');
              return;
            }
            HapticFeedback.selectionClick();
            setState(() {
              _selectedSize = size;
            });
          },
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isSelected ? textColor : cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? textColor : (isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant),
                width: isSelected ? 2 : 1,
              ),
              boxShadow: isSelected && !isDark
                  ? [
                BoxShadow(
                  color: textColor.withOpacity(0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
                  : null,
            ),
            child: Center(
              child: Text(
                size,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontFamily: kFont,
                  color: isSelected ? (isDark ? Colors.black : Colors.white) : textColor,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildColorSelector(Color textColor, Color cardColor, bool isDark) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: _colors.map((c) {
        final isSelected = _selectedColor == c.name;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() {
              _selectedColor = c.name;
              _imageIndex = 0;
              // Picked size may be sold out in this colour: ask again.
              if (_selectedSize.isNotEmpty && _isSoldOut(_selectedSize)) _selectedSize = '';
            });
            if (_galleryController.hasClients) _galleryController.jumpToPage(0);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? textColor
                    : (isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant),
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: c.color ?? Colors.grey,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black12),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  c.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontFamily: kFont,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildQuantitySelector(Color textColor, Color cardColor, bool isDark) {
    final borderColor = isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant.withOpacity(0.3);

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _QuantityButton(
            icon: Icons.remove_rounded,
            onTap: () {
              if (_quantity > 1) {
                HapticFeedback.selectionClick();
                setState(() {
                  _quantity--;
                });
              }
            },
            iconColor: textColor,
          ),
          Container(
            width: 40,
            alignment: Alignment.center,
            child: Text(
              '$_quantity',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFamily: kFont,
                color: textColor,
              ),
            ),
          ),
          _QuantityButton(
            icon: Icons.add_rounded,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _quantity++;
              });
            },
            iconColor: textColor,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(CartModel cart, Color textColor, bool isDark) {
    return Row(
      children: [
        Expanded(
          flex: 1,
          child: OutlinedButton(
            onPressed: () {
              final error = _variantError();
              if (error != null) {
                _showSnack(error);
                return;
              }
              HapticFeedback.mediumImpact();
              for (int i = 0; i < _quantity; i++) {
                cart.addItem(
                  id: _cartLineId,
                  name: _cartLineName,
                  imageUrl: _activeImage,
                  price: widget.product.price,
                );
              }
              _showSnack('$_cartLineName added to cart');
              Navigator.of(context).pop();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: textColor,
              side: BorderSide(color: textColor, width: 1.5),
              minimumSize: const Size(0, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'ADD TO CART',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFamily: kFont,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 1,
          child: ElevatedButton(
            onPressed: () {
              HapticFeedback.mediumImpact();
              _navigateToBuyNow();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.goldDark,
              foregroundColor: AppColors.card,
              minimumSize: const Size(0, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              'BUY NOW · COD',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFamily: kFont,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration(Color cardColor, bool isDark) => BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : AppColors.outlineVariant.withOpacity(0.2)),
        boxShadow: isDark ? [] : [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      );

  Widget _cardTitle(String text, Color textColor) => Text(
        text,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          fontFamily: kFont,
          color: textColor,
        ),
      );

  Widget _buildProductDetails(Color textColor, Color cardColor, Color mutedColor, bool isDark) {
    final fabric = _str(_details?['fabric']);
    final highlights = _strings(_details?['highlights']);
    final sku = _str(_details?['sku'] ?? widget.product.metadata?['sku']);
    final pieces = _maps(_details?['pieces'])
        .where((p) => _str(p['label']).isNotEmpty && _maps(p['items']).isNotEmpty)
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unstitched suit: what comes in the box
          if (pieces.isNotEmpty) ...[
            _cardTitle("What's in the suit", textColor),
            const SizedBox(height: 12),
            for (final piece in pieces) ...[
              Text(
                _str(piece['label']),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFamily: kFont, color: textColor),
              ),
              const SizedBox(height: 4),
              for (final item in _maps(piece['items']))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _str(item['note']).isEmpty
                              ? _str(item['name'])
                              : '${_str(item['name'])} (${_str(item['note'])})',
                          style: TextStyle(fontSize: 13, fontFamily: kFont, color: mutedColor, height: 1.4),
                        ),
                      ),
                      if (item['length'] != null) ...[
                        const SizedBox(width: 12),
                        Text(
                          '${_str(item['length'])} ${_str(item['unit']).isEmpty ? 'M' : _str(item['unit'])}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFamily: kFont, color: textColor),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 6),
          ],
          _cardTitle('Product Details', textColor),
          const SizedBox(height: 12),
          if (fabric.isNotEmpty) _buildDetailItem('• Fabric: $fabric', mutedColor),
          for (final h in highlights) _buildDetailItem('• $h', mutedColor),
          if (fabric.isEmpty && highlights.isEmpty)
            _buildDetailItem('• Premium quality fabric with reinforced stitching', mutedColor),
          if (sku.isNotEmpty) _buildDetailItem('• SKU: $sku', mutedColor),
          if (_str(_details?['disclaimer']).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _str(_details?['disclaimer']),
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, fontFamily: kFont, color: mutedColor, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailItem(String text, Color mutedColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontFamily: kFont,
          color: mutedColor,
          height: 1.6,
        ),
      ),
    );
  }

  Widget _buildCareInstructions(Color textColor, Color cardColor, Color mutedColor, bool isDark) {
    final tiles = _careTiles;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('Care Instructions', textColor),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final tileWidth = (constraints.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final c in tiles)
                    Container(
                      width: tileWidth,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _str(c['title']),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFamily: kFont,
                              color: _str(c['title']) == 'Do Not' ? AppColors.saleRed : AppColors.goldDark,
                            ),
                          ),
                          if (_str(c['text']).isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              _str(c['text']),
                              style: TextStyle(fontSize: 12, fontFamily: kFont, color: mutedColor, height: 1.4),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// Admin's custom sections, then Shipping, Returns and FAQs as expandable rows.
  Widget _buildMoreInfo(Color textColor, Color cardColor, Color mutedColor, bool isDark) {
    final bodyStyle = TextStyle(fontSize: 13, fontFamily: kFont, color: mutedColor, height: 1.6);
    final custom = _maps(_details?['customSections'])
        .where((s) => _str(s['title']).isNotEmpty && _str(s['body']).isNotEmpty)
        .toList();

    final shipping = _ownText(_details?['shipping']) ??
        (_str(_settings?['shippingText']).isNotEmpty ? _str(_settings?['shippingText']) : _defaultShipping);

    final returnsOwn = _ownText(_details?['returns']);
    final returnsTitle = returnsOwn != null
        ? 'Returns for this item'
        : (_str(_settings?['returnsTitle']).isNotEmpty ? _str(_settings?['returnsTitle']) : _defaultReturnsTitle);
    final returnsText = returnsOwn ??
        (_str(_settings?['returnsText']).isNotEmpty ? _str(_settings?['returnsText']) : _defaultReturnsText);
    final storePoints = _strings(_settings?['returnsPoints']);
    final returnsPoints = returnsOwn != null
        ? const <String>[]
        : (storePoints.isNotEmpty ? storePoints : _defaultReturnsPoints);

    final storeFaqs = _maps(_settings?['faqs']);
    final faqs = [
      ..._maps(_details?['faqs']),
      ...(storeFaqs.isNotEmpty ? storeFaqs : _defaultFaqs.map((f) => Map<String, dynamic>.from(f))),
    ].where((f) => _str(f['q']).isNotEmpty && _str(f['a']).isNotEmpty).toList();

    Widget section(String title, List<Widget> children) => Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            iconColor: textColor,
            collapsedIconColor: mutedColor,
            title: Text(
              title,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamily: kFont, color: textColor),
            ),
            children: children,
          ),
        );

    Widget customBody(Map<String, dynamic> s) {
      final kind = _str(s['kind']);
      final lines = _str(s['body']).split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
      if (kind == 'bullets') {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final l in lines) Text('• $l', style: bodyStyle)],
        );
      }
      if (kind == 'table') {
        return Column(
          children: [
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        l.contains('|') ? l.substring(0, l.indexOf('|')).trim() : l,
                        style: bodyStyle.copyWith(fontWeight: FontWeight.w600, color: textColor),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        l.contains('|') ? l.substring(l.indexOf('|') + 1).trim() : '',
                        style: bodyStyle,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      }
      return Text(_str(s['body']), style: bodyStyle);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        children: [
          for (final s in custom) section(_str(s['title']), [customBody(s)]),
          section('Shipping & Delivery', [Text(shipping, style: bodyStyle)]),
          section('Returns & Exchanges', [
            Text(returnsTitle, style: bodyStyle.copyWith(fontWeight: FontWeight.w700, color: textColor)),
            const SizedBox(height: 4),
            Text(returnsText, style: bodyStyle),
            for (final p in returnsPoints) Text('• $p', style: bodyStyle),
          ]),
          if (faqs.isNotEmpty)
            section('FAQs', [
              for (final f in faqs) ...[
                Text(_str(f['q']), style: bodyStyle.copyWith(fontWeight: FontWeight.w700, color: textColor)),
                const SizedBox(height: 2),
                Text(_str(f['a']), style: bodyStyle),
                const SizedBox(height: 10),
              ],
            ]),
        ],
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color iconColor;

  const _QuantityButton({
    required this.icon,
    required this.onTap,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }
}

/// A colour option shown on the product page.
class _ColorOption {
  final String name;
  final Color? color;
  final List<String> images;
  /// Raw admin value, e.g. "#C8A27A|S:5_M:0_L:3" (colour + stock per size).
  final String rawHex;
  const _ColorOption(this.name, this.color, [this.images = const [], this.rawHex = '']);
}
