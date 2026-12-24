// models.dart

/// MySQL DECIMAL columns (price, original_price, stock, etc.) often arrive
/// as Strings (or occasionally null) rather than raw ints depending on the
/// driver config — this coerces any of those shapes into a safe int.
int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is double) return value.round();
  if (value is String) return int.tryParse(value) ?? (double.tryParse(value)?.round() ?? fallback);
  return fallback;
}

/// Same idea but returns null instead of a fallback — for optional int
/// fields like original_price / discount_percent that can legitimately
/// be absent.
int? _toIntOrNull(dynamic value) {
  if (value == null) return null;
  return _toInt(value);
}

class BannerSlide {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String? category; // Optional: links banner CTA to a category page
  /// Category names linked to this collection in the admin panel.
  final List<String> categories;

  const BannerSlide({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    this.category,
    this.categories = const [],
  });

  /// Accepts both the old format (id / image_url) and K-TEX collections
  /// from GET /api/collections (_id / name / description / image / slug).
  factory BannerSlide.fromJson(Map<String, dynamic> json) {
    return BannerSlide(
      id: (json['_id'] ?? json['id'])?.toString() ?? '',
      title: (json['title'] ?? json['name'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? json['description'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? json['image'] ?? '').toString(),
      category: (json['category'] ?? json['name'])?.toString(),
      categories: (json['categories'] is List ? json['categories'] as List : const [])
          .map((c) => (c is Map ? c['name'] : c)?.toString().trim() ?? '')
          .where((n) => n.isNotEmpty)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'image_url': imageUrl,
      'category': category,
      'categories': categories,
    };
  }
}

/// Unified Product model - used everywhere in the app
class Product {
  final String id;
  final String name;
  final String imageUrl;
  final int price;
  final int? originalPrice;      // For flash sales
  final int? discountPercent;    // For flash sales
  final String? soldLabel;       // For new arrivals/for you
  final int stock;               // Units left — drives in-stock/out-of-stock display
  final bool isPremium;
  final String? category;        // Optional categorization
  final Map<String, dynamic>? metadata; // For extra fields

  const Product({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.price,
    this.originalPrice,
    this.discountPercent,
    this.soldLabel,
    this.stock = 0,
    this.isPremium = false,
    this.category,
    this.metadata,
  });

  /// Accepts both the old format and K-TEX products from GET /api/products:
  /// `_id`, `images[].url`, `price` (regular), `discountPrice` (sale price),
  /// `pageType`, `category`, `stock`, `isFeatured`, `isNewArrival`, `colors`.
  factory Product.fromJson(Map<String, dynamic> json) {
    // Image: image_url → images[0].url → colors[0].images[0].url
    String image = (json['image_url'] ?? '').toString();
    final images = json['images'];
    if (image.isEmpty && images is List && images.isNotEmpty) {
      final first = images.first;
      image = (first is Map ? first['url'] : first)?.toString() ?? '';
    }
    final colors = json['colors'];
    if (image.isEmpty && colors is List && colors.isNotEmpty) {
      final c = colors.first;
      final cImages = c is Map ? c['images'] : null;
      if (cImages is List && cImages.isNotEmpty && cImages.first is Map) {
        image = cImages.first['url']?.toString() ?? '';
      }
    }

    // Price: on K-TEX, discountPrice (when > 0 and lower) is what the customer pays.
    final regular = _toInt(json['price']);
    final sale = _toInt(json['discountPrice']);
    final onSale = sale > 0 && sale < regular;
    final price = onSale ? sale : regular;
    final originalPrice =
        _toIntOrNull(json['original_price']) ?? (onSale ? regular : null);
    final discount = _toIntOrNull(json['discount_percent']) ??
        (onSale ? (((regular - sale) * 100) / regular).round() : null);

    String? label = json['sold_label']?.toString();
    if (label == null) {
      if (json['isNewArrival'] == true) {
        label = 'New Arrival';
      } else if (json['isFreeDelivery'] == true) {
        label = 'Free Delivery';
      }
    }

    final meta = <String, dynamic>{
      if (json['metadata'] is Map) ...Map<String, dynamic>.from(json['metadata']),
      if (json['slug'] != null) 'slug': json['slug'],
      if (json['pageType'] != null) 'pageType': json['pageType'],
      if (json['subCategory'] != null) 'subCategory': json['subCategory'],
      if (json['sku'] != null) 'sku': json['sku'],
      if (colors is List) 'colors': colors,
      if (json['sizes'] is List) 'sizes': json['sizes'],
      if (json['ratings'] != null) 'ratings': json['ratings'],
      if (json['numOfReviews'] != null) 'numOfReviews': json['numOfReviews'],
    };

    return Product(
      id: (json['_id'] ?? json['id'])?.toString() ?? '',
      name: (json['name'] ?? '').toString(),
      imageUrl: image,
      price: price,
      originalPrice: originalPrice,
      discountPercent: discount,
      soldLabel: label,
      stock: _toInt(json['stock']),
      isPremium: json['is_premium'] == true || json['isFeatured'] == true,
      category: (json['category'] ?? json['pageType'])?.toString(),
      metadata: meta.isEmpty ? null : meta,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'image_url': imageUrl,
      'price': price,
      'original_price': originalPrice,
      'discount_percent': discountPercent,
      'sold_label': soldLabel,
      'stock': stock,
      'is_premium': isPremium,
      'category': category,
      'metadata': metadata,
    };
  }
}

// Keep these for backward compatibility, but they'll use Product internally

class FlashSaleProduct {
  final String id;
  final String name;
  final String imageUrl;
  final int price;
  final int originalPrice;
  final int discountPercent;
  final String? soldLabel;
  final int stock;
  final bool isPremium;

  const FlashSaleProduct({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.price,
    required this.originalPrice,
    required this.discountPercent,
    this.soldLabel,
    this.stock = 0,
    this.isPremium = false,
  });

  Product toProduct() {
    return Product(
      id: id,
      name: name,
      price: price,
      imageUrl: imageUrl,
      soldLabel: soldLabel,
      stock: stock,
      isPremium: isPremium,
    );
  }
}

class NewArrivalProduct {
  final String id;
  final String name;
  final String imageUrl;
  final int price;
  final String soldLabel;
  final int stock;
  final bool isPremium;

  const NewArrivalProduct({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.price,
    required this.soldLabel,
    this.stock = 0,
    this.isPremium = false,
  });

  Product toProduct() => Product(
    id: id,
    name: name,
    imageUrl: imageUrl,
    price: price,
    soldLabel: soldLabel,
    stock: stock,
    isPremium: isPremium,
  );
}

class ForYouProduct {
  final String id;
  final String name;
  final String imageUrl;
  final int price;
  final String soldLabel;
  final int stock;
  final bool isPremium;

  const ForYouProduct({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.price,
    required this.soldLabel,
    this.stock = 0,
    this.isPremium = false,
  });

  Product toProduct() => Product(
    id: id,
    name: name,
    imageUrl: imageUrl,
    price: price,
    soldLabel: soldLabel,
    stock: stock,
    isPremium: isPremium,
  );
}