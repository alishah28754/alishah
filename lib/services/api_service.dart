// lib/services/api_service.dart
import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ktex_home/config/environment.dart';
import 'package:ktex_home/models/models.dart';
import 'package:ktex_home/models/order_model.dart';

/// Firebase authentication helpers
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<User?> signUp(String email, String password) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } catch (e) {
      print('Error: $e');
      return null;
    }
  }

  Future<User?> signIn(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } catch (e) {
      print('Error: $e');
      return null;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  User? getCurrentUser() {
    return _auth.currentUser;
  }

  bool isLoggedIn() {
    return _auth.currentUser != null;
  }

  String? getUserId() {
    return _auth.currentUser?.uid;
  }

  String? getUserEmail() {
    return _auth.currentUser?.email;
  }

  String? getUserName() {
    return _auth.currentUser?.displayName;
  }
}

/// API Exception
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// Machine-readable reason from the backend, e.g. 'VOUCHER_REJECTED'.
  final String? code;

  const ApiException(this.message, [this.statusCode, this.code]);

  @override
  String toString() => message;
}

/// A discount code the backend has accepted.
class Voucher {
  final String code;
  final int amount; // PKR off the order
  final bool firstOrderOnly;

  const Voucher({required this.code, required this.amount, required this.firstOrderOnly});
}

/// API Service
class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  String get baseUrl => Environment.apiBaseUrl;

  // ------------------------------------------------------------
  // Login session with the website backend
  // ------------------------------------------------------------
  // The app still signs users in with Firebase. After each sign-in,
  // syncUser() sends the Firebase ID token to /auth/firebase-login and the
  // backend returns its own login token (the same kind the website uses).
  // That token is saved here and sent on orders, My Orders and wishlist.

  static const _kToken = 'backendToken';
  static const _kTokenEmail = 'backendTokenEmail';

  Future<String?> _getToken() async {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null; // Firebase not initialised (e.g. Chrome) → guest
    }
    if (user == null) return null; // signed out → act as guest
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_kToken);
    final owner = prefs.getString(_kTokenEmail);
    final email = (user.email ?? '').toLowerCase();
    if (token != null && token.isNotEmpty && (owner == null || owner == email)) {
      return token;
    }
    // No saved token for this user yet (e.g. app updated while signed in).
    try {
      await syncUser();
      return prefs.getString(_kToken);
    } catch (_) {
      return null;
    }
  }

  /// Forget the backend login token (call on sign-out; optional — the token
  /// is ignored automatically once Firebase is signed out).
  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kTokenEmail);
  }

  Future<Map<String, String>> _headers({bool auth = false}) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (auth) {
      final token = await _getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = baseUrl.replaceFirst(RegExp(r'/$'), '');
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$cleanPath').replace(queryParameters: query);
  }

  dynamic _unwrap(http.Response res) {
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }
    final map = body is Map<String, dynamic> ? body : null;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return map?['data'];
    }
    throw ApiException(
      map?['message'] ?? 'Request failed (${res.statusCode}).',
      res.statusCode,
      map?['code']?.toString(),
    );
  }

  /// Every request gives up after this long instead of hanging the UI.
  static const Duration _timeout = Duration(seconds: 12);

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Server is taking too long. Please try again.');
    }
  }

  Future<dynamic> get(String path,
      {Map<String, String>? query, bool auth = false}) async {
    final res = await _send(
        http.get(_uri(path, query), headers: await _headers(auth: auth)));
    return _unwrap(res);
  }

  Future<dynamic> post(String path,
      {Map<String, dynamic>? body, bool auth = false}) async {
    final res = await _send(http.post(_uri(path),
        headers: await _headers(auth: auth), body: jsonEncode(body ?? const {})));
    return _unwrap(res);
  }

  Future<dynamic> put(String path,
      {Map<String, dynamic>? body, bool auth = false}) async {
    final res = await _send(http.put(_uri(path),
        headers: await _headers(auth: auth), body: jsonEncode(body ?? const {})));
    return _unwrap(res);
  }

  Future<dynamic> delete(String path, {bool auth = false}) async {
    final res = await _send(
        http.delete(_uri(path), headers: await _headers(auth: auth)));
    return _unwrap(res);
  }

  // ============================================================
  // CATALOG — website backend (same products as https://www.ktexstore.com)
  // ============================================================

  static const _pageTypes = {'Men', 'Women', 'Kids', 'Sale'};

  List<Product> _productList(dynamic data) {
    final list = data is List
        ? data
        : (data is Map<String, dynamic> ? (data['items'] ?? data['data'] ?? []) : const []);
    return (list as List)
        .whereType<Map<String, dynamic>>()
        .map(Product.fromJson)
        .where((p) => p.id.isNotEmpty)
        .toList();
  }

  /// Home hero slides = the website's "Shop by Collection" tiles.
  /// Empty list → the app shows its built-in banners.
  Future<List<BannerSlide>> fetchBanners() async {
    final data = await get('/collections');
    final list = data is List ? data : const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(BannerSlide.fromJson)
        .where((b) => b.imageUrl.isNotEmpty)
        .toList();
  }

  /// GET /api/products. [category] may be Men / Women / Kids / Sale
  /// (website page type) or a category name.
  Future<List<Product>> fetchProducts({
    String? search,
    String? category,
    String? parentCategory,
    bool? isPremium,
    bool? isNewArrival,
    bool? isBestSeller,
    bool? isFlashSale,
    bool? isForYou,
    String? sort,
    int page = 1,
    int limit = 100,
  }) async {
    String? pageType;
    String? cat;
    for (final value in [parentCategory, category]) {
      final v = value?.trim() ?? '';
      if (v.isEmpty) continue;
      if (_pageTypes.contains(v)) {
        pageType = v;
      } else {
        cat = v;
      }
    }
    if (isFlashSale == true) pageType = 'Sale';

    String? sortBy = sort;
    if (sortBy == null && isBestSeller == true) sortBy = 'top-rated';
    if (sortBy == null && isForYou == true) sortBy = 'popular';

    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (pageType != null) 'pageType': pageType,
      if (cat != null) 'category': cat,
      if (isPremium == true) 'featured': 'true',
      if (isNewArrival == true) 'newArrival': 'true',
      if (sortBy != null) 'sort': sortBy,
    };
    final data = await get('/products', query: query);
    return _productList(data);
  }

  /// Website "Sale".
  Future<List<Product>> fetchFlashSale() async {
    final sale = await fetchProducts(isFlashSale: true, limit: 20);
    if (sale.isNotEmpty) return sale;
    final all = await fetchProducts(limit: 60);
    return all.where((p) => p.originalPrice != null).take(20).toList();
  }

  /// Website "New Arrivals".
  Future<List<Product>> fetchNewArrivals() async {
    final items = await fetchProducts(isNewArrival: true, limit: 20);
    if (items.isNotEmpty) return items;
    return fetchProducts(sort: 'newest', limit: 20);
  }

  Future<List<Product>> fetchForYou() async {
    return fetchProducts(isForYou: true, limit: 20);
  }

  Future<List<Product>> fetchBestSellers() async {
    try {
      return await fetchProducts(isBestSeller: true, limit: 20);
    } catch (_) {
      return [];
    }
  }

  /// POST /api/auth/firebase-login — exchanges the Firebase ID token for the
  /// website backend's login token and saves it. Creates the customer in the
  /// website's database on first login (shows in the admin panel's Users).
  Future<Map<String, dynamic>> syncUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw const ApiException('Not signed in.');
    final idToken = await user.getIdToken(true);

    final res = await _send(http.post(
      _uri('/auth/firebase-login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'token': idToken,
        'email': user.email,
        'displayName': user.displayName,
      }),
    ));

    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}

    final token = body?['token']?.toString();
    if (res.statusCode < 200 || res.statusCode >= 300 || token == null || token.isEmpty) {
      throw ApiException(
        body?['message']?.toString() ?? 'Login with server failed (${res.statusCode}).',
        res.statusCode,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kToken, token);
    await prefs.setString(_kTokenEmail, (user.email ?? '').toLowerCase());

    final backendUser = body?['user'];
    return backendUser is Map<String, dynamic> ? backendUser : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> fetchCategories({String? parent}) async {
    final query = <String, String>{
      if (parent != null && parent.trim().isNotEmpty) 'parent': parent.trim(),
    };
    final data = await get('/categories', query: query.isEmpty ? null : query);
    final list = data is List ? data : const [];
    return list.cast<Map<String, dynamic>>();
  }

  // ============================================================
  // ORDERS
  // ============================================================

  /// GET /api/orders/voucher/:code. Throws [ApiException] with code
  /// 'VOUCHER_REJECTED' when the discount code does not exist.
  Future<Voucher> checkVoucher(String code) async {
    final data = await get('/orders/voucher/${Uri.encodeComponent(code.trim())}');
    final map = data as Map<String, dynamic>;
    return Voucher(
      code: map['code'].toString(),
      amount: _num(map['amount']),
      firstOrderOnly: map['firstOrderOnly'] == true,
    );
  }

  /// Places the order on the website backend (POST /api/orders/guest).
  /// Works for guests and signed-in users (the login token links the order
  /// to the customer). The order shows in the website's admin panel.
  ///
  /// [payload] is the app's checkout format (items, name, email, phone,
  /// address, city, zip, payment_method, transaction_id); it is converted here.
  Future<Order> createOrder(Map<String, dynamic> payload) async {
    final items = (payload['items'] as List? ?? const [])
        .whereType<Map>()
        .map((i) {
          // Cart line id from the product page: "<productId>-<size>|<colour>"
          final rawId = (i['product_id'] ?? i['id'])?.toString() ?? '';
          final idMatch =
              RegExp(r'^([0-9a-fA-F]{24})(?:-([^|]*))?(?:\|(.+))?$').firstMatch(rawId);
          String name = i['name']?.toString() ?? '';
          String? size = i['size']?.toString() ?? idMatch?.group(2);
          String? color = i['color']?.toString() ?? idMatch?.group(3);
          // Name from the product page: "Product (M, Black)" or "Product (M)"
          final nameMatch = RegExp(r'^(.*) \(([^,()]+)(?:, ([^()]+))?\)$').firstMatch(name);
          if (nameMatch != null) {
            name = nameMatch.group(1)!;
            size ??= nameMatch.group(2);
            color ??= nameMatch.group(3);
          }
          return <String, dynamic>{
            if (idMatch != null) 'product': idMatch.group(1),
            'name': name,
            'price': i['price'] is num ? i['price'] : num.tryParse('${i['price']}') ?? 0,
            'quantity': i['quantity'] is num ? i['quantity'] : int.tryParse('${i['quantity']}') ?? 1,
            'image': i['image_url']?.toString() ?? '',
            'size': (size != null && size.isNotEmpty) ? size : 'Not selected',
            'color': (color != null && color.isNotEmpty) ? color : 'Not selected',
          };
        })
        .toList();

    final city = payload['city']?.toString().trim() ?? '';
    final method = _paymentMethodToWebsite(payload['payment_method']?.toString());
    final txn = payload['transaction_id']?.toString().trim() ?? '';

    final body = <String, dynamic>{
      'orderItems': items,
      'email': payload['email']?.toString().trim(),
      'shippingAddress': {
        'fullName': payload['name']?.toString().trim() ?? '',
        'phone': payload['phone']?.toString().trim() ?? '',
        'street': payload['address']?.toString().trim() ?? '',
        'city': city,
        // Province is required by the backend; the app form doesn't ask for it yet.
        'province': payload['province']?.toString().trim().isNotEmpty == true
            ? payload['province'].toString().trim()
            : _provinceForCity(city),
        'zipCode': payload['zip']?.toString() ?? '',
        'country': 'Pakistan',
      },
      'paymentInfo': {
        'method': method,
        'status': 'pending',
        if (txn.isNotEmpty) 'transactionId': txn,
      },
      'notes': 'Placed from K-TEX Android app',
      // The backend checks the code and takes the discount off the total.
      if (payload['voucher_code'] != null) 'voucherCode': payload['voucher_code'],
      // Base64 data URI; the backend uploads it to Cloudinary (same as website).
      if (payload['payment_screenshot'] != null)
        'paymentScreenshot': payload['payment_screenshot'],
    };

    final data = await post('/orders/guest', body: body, auth: true);
    return _orderFromWebsite(data as Map<String, dynamic>);
  }

  /// GET /api/orders/track/:id (order number or courier tracking number).
  /// Signed-in users get the full order from My Orders when it matches.
  Future<Order> trackOrder(String orderNumber) async {
    final id = orderNumber.trim();
    try {
      final mine = await fetchMyOrders();
      for (final o in mine) {
        if (o.id == id || o.tracking == id) return o;
      }
    } catch (_) {}
    final data = await get('/orders/track/$id');
    return _orderFromWebsite(data as Map<String, dynamic>);
  }

  /// GET /api/orders/my-orders — needs a signed-in user.
  Future<List<Order>> fetchMyOrders() async {
    final data = await get('/orders/my-orders', auth: true);
    final list = data is List ? data : const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(_orderFromWebsite)
        .toList();
  }

  /// Province from the city the customer typed (the checkout form has no
  /// province field). Unknown cities → "Not provided" (staff confirm).
  static String _provinceForCity(String city) {
    final c = city.toLowerCase();
    const map = <String, List<String>>{
      'Islamabad Capital Territory': ['islamabad'],
      'Punjab': [
        'lahore', 'rawalpindi', 'faisalabad', 'multan', 'gujranwala', 'sialkot',
        'gujrat', 'sargodha', 'bahawalpur', 'sheikhupura', 'jhelum', 'sahiwal',
        'rahim yar khan', 'okara', 'kasur', 'wah', 'taxila', 'attock', 'chakwal',
        'mandi bahauddin', 'dera ghazi khan', 'mianwali', 'khanewal', 'vehari',
        'murree', 'kharian', 'hafizabad', 'narowal', 'jhang', 'chiniot', 'toba tek singh',
      ],
      'Sindh': ['karachi', 'hyderabad', 'sukkur', 'larkana', 'nawabshah', 'mirpur khas', 'thatta', 'jacobabad'],
      'Khyber Pakhtunkhwa': [
        'peshawar', 'abbottabad', 'mardan', 'swat', 'mingora', 'kohat', 'nowshera',
        'mansehra', 'dera ismail khan', 'haripur', 'charsadda', 'bannu', 'swabi',
      ],
      'Balochistan': ['quetta', 'gwadar', 'turbat', 'khuzdar', 'sibi'],
      'Azad Kashmir': ['muzaffarabad', 'mirpur', 'kotli', 'bagh', 'rawalakot'],
      'Gilgit-Baltistan': ['gilgit', 'skardu', 'hunza'],
    };
    for (final entry in map.entries) {
      if (entry.value.any((name) => c.contains(name))) return entry.key;
    }
    return 'Not provided';
  }

  static String _paymentMethodToWebsite(String? appMethod) {
    switch (appMethod) {
      case 'easypaisa':
        return 'easypaisa';
      case 'jazzcash':
        return 'jazzcash';
      case 'bank':
      case 'bank_transfer':
        return 'bank_transfer';
      default:
        return 'cod';
    }
  }

  static String _paymentLabel(String? method) {
    switch (method) {
      case 'easypaisa':
        return 'EasyPaisa';
      case 'jazzcash':
        return 'JazzCash';
      case 'bank_transfer':
        return 'Bank Transfer';
      case 'stripe':
        return 'Card';
      default:
        return 'Cash on Delivery';
    }
  }

  static String _statusLabel(String? status) {
    switch (status) {
      case 'shipped':
        // The order screens (filter, count, progress bar) know this step as 'In Transit'.
        return 'In Transit';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      case 'returned':
        return 'Returned';
      case 'confirmed':
        return 'Confirmed';
      default:
        return 'Processing'; // pending / processing
    }
  }

  static String _formatDate(dynamic value) {
    final d = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (d == null) return '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  static int _num(dynamic v) => v is num ? v.round() : (num.tryParse('$v') ?? 0).round();

  /// Converts a website order (MongoDB) into the app's [Order].
  Order _orderFromWebsite(Map<String, dynamic> json) {
    final rawItems = json['orderItems'] is List ? json['orderItems'] as List : const [];
    final items = rawItems.whereType<Map>().map((i) {
      final product = i['product'];
      String image = i['image']?.toString() ?? '';
      if (image.isEmpty && product is Map && product['images'] is List) {
        final imgs = product['images'] as List;
        if (imgs.isNotEmpty) {
          final f = imgs.first;
          image = (f is Map ? f['url'] : f)?.toString() ?? '';
        }
      }
      return OrderItem(
        name: i['name']?.toString() ?? '',
        price: _num(i['price']),
        quantity: _num(i['quantity']) == 0 ? 1 : _num(i['quantity']),
        imageUrl: image,
      );
    }).toList();

    final payment = json['paymentInfo'] is Map ? json['paymentInfo']['method'] : json['paymentMethod'];
    final orderNo = (json['orderNumber'] ?? json['_id'] ?? '').toString();

    return Order(
      id: orderNo,
      date: _formatDate(json['createdAt']),
      items: items.fold<int>(0, (sum, i) => sum + i.quantity),
      total: _num(json['totalPrice']),
      status: _statusLabel(json['orderStatus']?.toString()),
      payment: payment == null && !json.containsKey('totalPrice') ? '' : _paymentLabel(payment?.toString()),
      tracking: (json['trackingNumber'] ?? orderNo).toString(),
      image: items.isNotEmpty ? items.first.imageUrl : '',
      orderItems: items,
    );
  }

  // ============================================================
  // CART & FAVOURITES
  // ============================================================

  Future<List<dynamic>> fetchCart() async {
    final data = await get('/cart', auth: true);
    return data is List ? data : const [];
  }

  Future<dynamic> addToCart(String productId, {int quantity = 1}) async {
    return post('/cart', body: {'product_id': productId, 'quantity': quantity}, auth: true);
  }

  Future<dynamic> updateCartItem(String productId, int quantity) async {
    return put('/cart/$productId', body: {'quantity': quantity}, auth: true);
  }

  Future<dynamic> removeFromCart(String productId) async {
    return delete('/cart/$productId', auth: true);
  }

  Future<dynamic> clearCart() async {
    return delete('/cart', auth: true);
  }

  /// Wishlist = website user's wishlist (GET /auth/me → data.wishlist).
  Future<List<Product>> fetchFavourites() async {
    final data = await get('/auth/me', auth: true);
    final list = (data is Map<String, dynamic> && data['wishlist'] is List)
        ? data['wishlist'] as List
        : const [];
    return _productList(list);
  }

  /// Cart line ids look like "<productId>-M|Black" → keep only the 24-char id.
  String _cleanId(String id) =>
      RegExp(r'[0-9a-fA-F]{24}').firstMatch(id)?.group(0) ?? id;

  Future<Set<String>> _wishlistIds() async =>
      (await fetchFavourites()).map((p) => p.id).toSet();

  /// PUT /auth/wishlist/:id toggles on the backend, so only call it when
  /// the state actually needs to change.
  Future<dynamic> addFavourite(String productId) async {
    final id = _cleanId(productId);
    if ((await _wishlistIds()).contains(id)) return null;
    return put('/auth/wishlist/$id', auth: true);
  }

  Future<dynamic> removeFavourite(String productId) async {
    final id = _cleanId(productId);
    if (!(await _wishlistIds()).contains(id)) return null;
    return put('/auth/wishlist/$id', auth: true);
  }
}