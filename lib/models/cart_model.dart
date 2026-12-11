// cart_model.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ktex_home/models/models.dart';

/// A single line in the cart. Uses ID for unique identification.
class CartItem {
  final String id;
  final String name;
  final String imageUrl;
  final int price;
  int quantity;

  CartItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.price,
    this.quantity = 1,
  });

  int get lineTotal => price * quantity;

  /// Create a copy with updated fields
  CartItem copyWith({int? quantity}) {
    return CartItem(
      id: id,
      name: name,
      imageUrl: imageUrl,
      price: price,
      quantity: quantity ?? this.quantity,
    );
  }

  /// For future API integration
  Map<String, dynamic> toJson() {
    return {
      'product_id': id,
      'name': name,
      'image_url': imageUrl,
      'price': price,
      'quantity': quantity,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['product_id']?.toString() ?? '',
      name: json['name'] ?? '',
      imageUrl: json['image_url'] ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Holds the cart contents and notifies listeners.
class CartModel extends ChangeNotifier {
  CartModel() {
    _loadFromLocal();
  }

  static const _kCart = 'cart_items_v1';

  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);

  bool get isEmpty => _items.isEmpty;

  int get totalItemCount =>
      _items.fold(0, (sum, item) => sum + item.quantity);

  int get subtotal => _items.fold(0, (sum, item) => sum + item.lineTotal);

  /// Adds one unit of a product using ID for uniqueness
  void addItem({
    required String id,
    required String name,
    required String imageUrl,
    required int price,
  }) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index >= 0) {
      _items[index] = _items[index].copyWith(
        quantity: _items[index].quantity + 1,
      );
    } else {
      _items.add(CartItem(
        id: id,
        name: name,
        imageUrl: imageUrl,
        price: price,
      ));
    }
    notifyListeners();
    _saveToLocal();
  }

  /// Add a product directly from a Product model
  void addProduct(Product product) {
    addItem(
      id: product.id,
      name: product.name,
      imageUrl: product.imageUrl,
      price: product.price,
    );
  }

  void incrementQuantity(String id) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index >= 0) {
      _items[index] = _items[index].copyWith(
        quantity: _items[index].quantity + 1,
      );
      notifyListeners();
      _saveToLocal();
    }
  }

  /// Decrements quantity; removes the line entirely once it hits zero.
  void decrementQuantity(String id) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) return;
    if (_items[index].quantity > 1) {
      _items[index] = _items[index].copyWith(
        quantity: _items[index].quantity - 1,
      );
    } else {
      _items.removeAt(index);
    }
    notifyListeners();
    _saveToLocal();
  }

  void removeItem(String id) {
    _items.removeWhere((i) => i.id == id);
    notifyListeners();
    _saveToLocal();
  }

  void clear() {
    _items.clear();
    notifyListeners();
    _saveToLocal();
  }

  /// Returns the quantity of a specific product in cart
  int getQuantity(String id) {
    final index = _items.indexWhere((i) => i.id == id);
    return index >= 0 ? _items[index].quantity : 0;
  }

  /// Check if a product is in cart
  bool isInCart(String id) {
    return _items.any((i) => i.id == id);
  }

  // Cart is kept on the phone so it survives closing the app.
  Future<void> _saveToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _kCart, jsonEncode(_items.map((i) => i.toJson()).toList()));
    } catch (_) {
      // Saving is best-effort; the in-memory cart still works.
    }
  }

  Future<void> _loadFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCart);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      final saved = list
          .whereType<Map<String, dynamic>>()
          .map(CartItem.fromJson)
          .where((i) => i.id.isNotEmpty && i.quantity > 0)
          .toList();
      // Anything added before loading finished stays; saved lines are merged in.
      for (final item in saved) {
        if (!_items.any((i) => i.id == item.id)) _items.add(item);
      }
      notifyListeners();
      _saveToLocal();
    } catch (_) {
      // Corrupt data → start with an empty cart.
    }
  }
}

/// App-wide access point: `CartScope.of(context)`
class CartScope extends InheritedNotifier<CartModel> {
  const CartScope({
    super.key,
    required CartModel cart,
    required super.child,
  }) : super(notifier: cart);

  static CartModel of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CartScope>();
    assert(scope != null, 'No CartScope found in the widget tree');
    return scope!.notifier!;
  }
}