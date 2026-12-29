// lib/pages/buy_now_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import 'package:ktex_home/core/app_colors.dart';
import 'package:ktex_home/widgets/ktex_ui.dart';
import 'package:ktex_home/models/cart_model.dart';
import 'package:ktex_home/models/models.dart';
import 'package:ktex_home/navigation/main_navigation_shell.dart';
import 'package:ktex_home/models/order_model.dart';
import 'package:ktex_home/screens/location_picker_screen.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:ktex_home/services/api_service.dart';
import 'package:ktex_home/widgets/voucher_field.dart';

class BuyNowScreen extends StatefulWidget {
  final Product product;

  /// Quantity chosen on the product page.
  final int initialQuantity;

  const BuyNowScreen({super.key, required this.product, this.initialQuantity = 1});

  @override
  State<BuyNowScreen> createState() => _BuyNowScreenState();
}

class _BuyNowScreenState extends State<BuyNowScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _transactionIdController = TextEditingController();

  String _selectedPaymentMethod = 'cod';
  String _selectedSize = 'M';
  String? _selectedColor;
  bool _isPlacing = false;
  Voucher? _voucher;
  int _quantity = 1;
  int _currentStep = 0;
  bool _showClaimCode = false;
  Uint8List? _screenshotBytes; // works on Android and Chrome
  bool _isImageUploaded = false;

  List<String> _cityAreas = [];
  bool _showAreasDropdown = false;
  bool _isLoadingAreas = false;

  final List<String> _sizes = ['S', 'M', 'L', 'XL', 'XXL'];
  // Same methods and accounts as the website checkout (ktex-frontend src/config.js).
  final List<Map<String, dynamic>> _paymentMethods = [
    {
      'id': 'cod',
      'name': 'Cash on Delivery',
      'subtitle': 'Pay when you receive your order',
      'icon': Icons.payments_outlined,
      'color': const Color(0xFF2ECC71),
      'details': <String>['Pay when you receive your order', 'No advance payment required'],
    },
    {
      'id': 'easypaisa',
      'name': 'EasyPaisa',
      'subtitle': 'Send to our EasyPaisa account',
      'icon': Icons.account_balance_wallet_outlined,
      'color': const Color(0xFF00A651),
      'details': <String>['Account Title: Wajid', 'Number: 03329230018'],
      'copy': '03329230018',
    },
    {
      'id': 'jazzcash',
      'name': 'JazzCash',
      'subtitle': 'Send to our JazzCash account',
      'icon': Icons.account_balance_wallet_outlined,
      'color': const Color(0xFFE30613),
      'details': <String>['Account Title: Tanzeela Khalid', 'Number: 03254324502'],
      'copy': '03254324502',
    },
    {
      'id': 'bank',
      'name': 'Bank Transfer',
      'subtitle': 'UBL bank account',
      'icon': Icons.account_balance,
      'color': const Color(0xFF1A73E8),
      'details': <String>[
        'Bank: UBL',
        'Account Title: Ktex',
        'Account #: 380291274',
        'IBAN: PK46UNIL0109000380291274',
      ],
      'copy': 'PK46UNIL0109000380291274',
    },
  ];

  Map<String, dynamic> get _currentMethod =>
      _paymentMethods.firstWhere((m) => m['id'] == _selectedPaymentMethod);

  @override
  void initState() {
    super.initState();
    _quantity = widget.initialQuantity < 1 ? 1 : widget.initialQuantity;
    // Product page passes the name as "Product (M, Black)".
    final m = RegExp(r'\(([^,()]+)(?:, ([^()]+))?\)$').firstMatch(widget.product.name);
    if (m != null) {
      _selectedSize = m.group(1)!.trim();
      _selectedColor = m.group(2)?.trim();
    }
  }

  final ImagePicker _imagePicker = ImagePicker();

  final Map<String, List<String>> _predefinedAreas = {
    'Islamabad': [
      'F-6', 'F-7', 'F-8', 'F-10', 'F-11', 'G-6', 'G-7', 'G-8', 'G-9', 'G-10',
      'G-11', 'I-8', 'I-9', 'I-10', 'E-7', 'E-8', 'D-12', 'D-13', 'Blue Area',
      'G-13', 'G-14', 'G-15', 'Rawal Lake View', 'Margalla Hills',
      'Shah Allah Ditta', 'Bahria Town Islamabad', 'Golf City', 'Capital Smart City'
    ],
    'Rawalpindi': [
      'Saddar', 'Cantt', 'Chaklala', 'Westridge', 'Gulrez', 'Mall Road', 'Sixth Road',
      'PWD Housing Society', 'Bahria Town Rawalpindi', 'DHA Rawalpindi',
      'Ghauri Town', 'Liaquat Bagh', 'Raja Bazaar', 'Tariqabad', 'Dhoke Khabba',
      'Islamabad Highway', 'Khaqan Town', 'Gulshan-e-Abad', 'Moti Mahal'
    ],
    'Lahore': [
      'Gulberg', 'Defence', 'Model Town', 'Johar Town', 'Wapda Town',
      'Muslim Town', 'Allama Iqbal Town', 'Garden Town', 'DHA Lahore',
      'Bahria Town Lahore', 'Lake City', 'Shadman', 'LDA Avenue', 'Cantt',
      'Mall Road', 'Anarkali', 'Icchra', 'Samnabad', 'Qurtaba Chowk'
    ],
    'Karachi': [
      'Clifton', 'Defence', 'Gulshan-e-Iqbal', 'Gulistan-e-Johar', 'North Nazimabad',
      'Korangi', 'Landhi', 'Malir', 'Lyari', 'Saddar', 'Tariq Road', 'DHA Karachi',
      'Bahria Town Karachi', 'Naya Nazimabad', 'Gulshan-e-Maymar', 'Shah Faisal Town'
    ],
    'Peshawar': [
      'Sadar', 'Cantt', 'University Town', 'Hayatabad', 'Gulbahar', 'Faqirabad',
      'Tahkal', 'Phase 7 Hayatabad', 'DHA Peshawar', 'Regi Model Town'
    ],
    'Quetta': [
      'Cantt', 'Satellite Town', 'Jinnah Town', 'Gulshan-e-Iqbal', 'University Road',
      'Meezan Chowk', 'Hazarganji', 'Kechi Baig'
    ],
    'Faisalabad': [
      'Cantt', 'Gulshan-e-Jinnah', 'New City', 'Gulberg', 'Madina Town',
      'People\'s Colony', 'DHA Faisalabad', 'Millat Town'
    ],
    'Multan': [
      'Cantt', 'Gulshan-e-Raza', 'Shah Rukn-e-Alam', 'Jalalpur', 'DHA Multan',
      'City Housing Scheme'
    ],
    'Sialkot': [
      'Cantt', 'Model Town', 'Gulshan-e-Iqbal', 'Khayaban-e-Sialkot',
      'Defence Housing Authority'
    ],
    'Gujranwala': [
      'Cantt', 'New City', 'Gulshan-e-Iqbal', 'Model Town', 'DHA Gujranwala'
    ],
    'Abbottabad': [
      'Cantt', 'Jinnahabad', 'Mirpur', 'Nawanshehr', 'Gulshan-e-Abbottabad'
    ],
    'Murree': [
      'Mall Road', 'GPO', 'Sunset View', 'Nathia Gali', 'Changla Gali',
      'Bansra Gali', 'Bhurban'
    ],
  };

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _transactionIdController.dispose();
    super.dispose();
  }

  double get subtotal => (widget.product.price * _quantity).toDouble();
  double get deliveryFee => subtotal >= kFreeDeliveryThreshold ? 0 : kDeliveryFee.toDouble();
  /// Never more than the items cost (same rule as the backend).
  double get discount {
    final amount = (_voucher?.amount ?? 0).toDouble();
    return amount > subtotal ? subtotal : amount;
  }
  double get totalPrice => subtotal + deliveryFee - discount;
  bool get isDeliveryFree => subtotal >= kFreeDeliveryThreshold;

  bool get isOnlinePayment =>
      _selectedPaymentMethod == 'easypaisa' ||
          _selectedPaymentMethod == 'jazzcash' ||
          _selectedPaymentMethod == 'bank';

  String? _validateTransactionId(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter transaction ID';
    }

    final cleanId = value.trim();

    if (_selectedPaymentMethod == 'easypaisa') {
      final easyPaisaPattern = RegExp(r'^(EP)?[0-9]{10,12}$');
      if (!easyPaisaPattern.hasMatch(cleanId.replaceAll(RegExp(r'^EP'), ''))) {
        return 'Enter valid Easypaisa ID (10-12 digits)';
      }
    } else if (_selectedPaymentMethod == 'jazzcash') {
      final jazzCashPattern = RegExp(r'^(JC)?[0-9]{10,12}$');
      if (!jazzCashPattern.hasMatch(cleanId.replaceAll(RegExp(r'^JC'), ''))) {
        return 'Enter valid JazzCash ID (10-12 digits)';
      }
    } else if (_selectedPaymentMethod == 'bank') {
      final bankPattern = RegExp(r'^(BT)?[0-9]{8,16}$');
      if (!bankPattern.hasMatch(cleanId.replaceAll(RegExp(r'^BT'), ''))) {
        return 'Enter valid Bank Transaction ID (8-16 digits)';
      }
    }

    return null;
  }

  void _loadCityAreas(String cityName) {
    if (cityName.isEmpty) {
      setState(() {
        _cityAreas = [];
        _showAreasDropdown = false;
        _isLoadingAreas = false;
      });
      return;
    }

    setState(() => _isLoadingAreas = true);

    String matchedCity = _findMatchingCity(cityName);
    if (matchedCity.isNotEmpty && _predefinedAreas.containsKey(matchedCity)) {
      final areas = _predefinedAreas[matchedCity]!;
      setState(() {
        _cityAreas = areas;
        _showAreasDropdown = areas.isNotEmpty;
        _isLoadingAreas = false;
      });
    } else {
      setState(() {
        _cityAreas = [];
        _showAreasDropdown = false;
        _isLoadingAreas = false;
      });
    }
  }

  String _findMatchingCity(String input) {
    final lowerInput = input.toLowerCase().trim();
    for (String city in _predefinedAreas.keys) {
      if (lowerInput.contains(city.toLowerCase()) ||
          city.toLowerCase().contains(lowerInput) ||
          _isSimilar(city, input)) {
        return city;
      }
    }
    return '';
  }

  bool _isSimilar(String a, String b) {
    final aLower = a.toLowerCase().replaceAll(' ', '');
    final bLower = b.toLowerCase().replaceAll(' ', '');
    return aLower.contains(bLower) || bLower.contains(aLower);
  }

  void _nextStep() {
    HapticFeedback.lightImpact();
    if (_currentStep == 0) {
      if (_formKey.currentState!.validate()) {
        setState(() {
          _currentStep = 1;
        });
      }
    } else if (_currentStep == 1) {
      if (isOnlinePayment) {
        if (!_isImageUploaded) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please upload transaction screenshot'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        final validationError = _transactionIdController.text.trim().isEmpty
            ? null
            : _validateTransactionId(_transactionIdController.text);
        if (validationError != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(validationError),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
      }
      setState(() {
        _currentStep = 2;
      });
    } else if (_currentStep == 2) {
      _placeOrder();
    }
  }

  void _prevStep() {
    HapticFeedback.lightImpact();
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 70,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        if (!mounted) return;
        setState(() {
          _screenshotBytes = bytes;
          _isImageUploaded = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Screenshot uploaded successfully!'),
            backgroundColor: AppColors.gold,
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error picking image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _removeImage() {
    setState(() {
      _screenshotBytes = null;
      _isImageUploaded = false;
    });
  }

  void _navigateToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const MainNavigationShell(),
      ),
          (route) => false,
    );
  }

  Future<void> _shareOnWhatsApp(Order order) async {
    final String message = '''
🛍️ *K-TEX ORDER DETAILS*
━━━━━━━━━━━━━━━━━━━━━

👤 *Customer Details*
Name: ${_nameController.text.trim()}
Email: ${_emailController.text.trim()}
Phone: ${_phoneController.text.trim()}
Address: ${_addressController.text.trim()}, ${_cityController.text.trim()}

📦 *Order Details*
Product: ${widget.product.name}
Size: $_selectedSize${_selectedColor != null ? '\nColour: $_selectedColor' : ''}
Quantity: $_quantity
Subtotal: Rs. ${subtotal.toStringAsFixed(0)}
Delivery: ${isDeliveryFree ? 'FREE' : 'Rs. 300'}${discount > 0 ? '\nDiscount (${_voucher!.code}): -Rs. ${discount.toStringAsFixed(0)}' : ''}
Total: Rs. ${totalPrice.toStringAsFixed(0)}

💳 *Payment Method*
${_currentMethod['name']}

${_transactionIdController.text.isNotEmpty ? 'Transaction ID: ${_transactionIdController.text.trim()}' : ''}

${isDeliveryFree ? '🎉 Free Delivery Applied!' : ''}

━━━━━━━━━━━━━━━━━━━━━
Thank you for shopping at K-TEX! 🙏
''';

    final String phoneNumber = '923333150067';
    final String encodedMessage = Uri.encodeComponent(message);

    bool whatsAppOpened = false;

    try {
      final String url = 'whatsapp://send?phone=$phoneNumber&text=$encodedMessage';
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
        whatsAppOpened = true;
      }
    } catch (e) {}

    if (!whatsAppOpened) {
      try {
        final String url = 'https://wa.me/$phoneNumber?text=$encodedMessage';
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
          whatsAppOpened = true;
        }
      } catch (e) {}
    }

    if (!whatsAppOpened) {
      try {
        final String url = 'https://api.whatsapp.com/send?phone=$phoneNumber&text=$encodedMessage';
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
          whatsAppOpened = true;
        }
      } catch (e) {}
    }

    if (!whatsAppOpened) {
      try {
        final String url = 'https://wa.me/$phoneNumber?text=$encodedMessage';
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          whatsAppOpened = true;
        }
      } catch (e) {}
    }

    if (mounted) {
      if (whatsAppOpened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Order confirmed! Redirecting to home...'),
            backgroundColor: AppColors.gold,
            duration: Duration(seconds: 2),
          ),
        );
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _navigateToHome();
          }
        });
      } else {
        await Clipboard.setData(ClipboardData(text: message));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open WhatsApp. Order details copied to clipboard!'),
            backgroundColor: AppColors.gold,
            duration: Duration(seconds: 3),
          ),
        );
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _navigateToHome();
          }
        });
      }
    }
  }

  Future<void> _placeOrder() async {
    if (_isPlacing) return;
    HapticFeedback.mediumImpact();
    setState(() => _isPlacing = true);

    // Product page passes "<productId>-<size>|<colour>" and "Name (M, Black)";
    // ApiService.createOrder turns that into the website's order format.
    final payload = <String, dynamic>{
      'items': [
        {
          'product_id': widget.product.id,
          'name': widget.product.name,
          'price': widget.product.price,
          'quantity': _quantity,
          'image_url': widget.product.imageUrl,
          'size': _selectedSize,
          if (_selectedColor != null) 'color': _selectedColor,
        }
      ],
      'name': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'phone': _phoneController.text.trim(),
      'address': _addressController.text.trim(),
      'city': _cityController.text.trim(),
      'zip': '',
      'payment_method': _selectedPaymentMethod,
      'transaction_id': _transactionIdController.text.trim(),
      if (_voucher != null) 'voucher_code': _voucher!.code,
      if (isOnlinePayment && _screenshotBytes != null)
        'payment_screenshot': 'data:image/jpeg;base64,${base64Encode(_screenshotBytes!)}',
    };

    Order order;
    try {
      order = await ApiService.instance.createOrder(payload);
    } on ApiException catch (e) {
      if (!mounted) return;
      final rejected = e.code == 'VOUCHER_REJECTED';
      setState(() {
        _isPlacing = false;
        if (rejected) _voucher = null; // the total on screen updates with it
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(rejected
              ? '${e.message} It has been removed. Please check the new total and place the order again.'
              : 'Could not place order: ${e.message}'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: rejected ? 7 : 4),
        ),
      );
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _isPlacing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Network error placing order. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!mounted) return;
    setState(() => _isPlacing = false);

    final orderModel = Provider.of<OrderModel>(context, listen: false);
    orderModel.addOrder(order);

    if (_selectedPaymentMethod == 'cod') {
      _showCODWhatsAppDialog(order);
    } else {
      _showOnlinePaymentDialog(order);
    }
  }

  void _showCODWhatsAppDialog(Order order) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(color: AppColors.goldContainer, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_outline, color: AppColors.goldDark, size: 48),
            ),
            const SizedBox(height: 16),
            const Text(
              'Order Placed Successfully!',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Confirm your order by sending the details via WhatsApp.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: AppColors.outline),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _shareOnWhatsApp(order);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat, size: 20),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Confirm on WhatsApp',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showOnlinePaymentDialog(Order order) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(color: AppColors.goldContainer, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_outline, color: AppColors.goldDark, size: 48),
            ),
            const SizedBox(height: 16),
            const Text(
              'Order Placed Successfully!',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Send confirmation via WhatsApp or continue to home.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: AppColors.outline),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _shareOnWhatsApp(order);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat, size: 20),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Send to WhatsApp',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _navigateToHome();
              },
              child: const Text(
                'Skip & Continue',
                style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: AppColors.outline),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = Theme.of(context).colorScheme.background;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).colorScheme.surface;

    return Scaffold(
      backgroundColor: bgColor,
      // Option A: chocolate bar like the website header
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1A1A1A) : AppColors.chocolate,
        foregroundColor: AppColors.card,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.background),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Buy Now',
          style: TextStyle(fontFamily: kSerifFont, fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.card),
        ),
        centerTitle: true,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.sand.withOpacity(0.6)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Step ${_currentStep + 1}/3',
              style: const TextStyle(fontFamily: kFont, fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.sand),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildStepIndicator(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _buildProductSummary(),
                    const SizedBox(height: 20),
                    _buildStepContent(),
                  ],
                ),
              ),
            ),
            _buildBottomButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      color: isDark ? const Color(0xFF1A1A1A) : AppColors.card,
      child: Row(
        children: [
          _buildStepCircle(0, 'Details', Icons.person_outline),
          Expanded(
            child: Container(
              height: 2,
              color: _currentStep >= 1 ? AppColors.goldDark : AppColors.outlineVariant,
            ),
          ),
          _buildStepCircle(1, 'Payment', Icons.payment_outlined),
          Expanded(
            child: Container(
              height: 2,
              color: _currentStep >= 2 ? AppColors.goldDark : AppColors.outlineVariant,
            ),
          ),
          _buildStepCircle(2, 'Confirm', Icons.check_circle_outline),
        ],
      ),
    );
  }

  Widget _buildStepCircle(int step, String label, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final isActive = _currentStep >= step;
    final isCurrent = _currentStep == step;

    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? AppColors.chocolate : (isDark ? const Color(0xFF1A1A1A) : AppColors.card),
            border: Border.all(color: isActive ? AppColors.chocolate : AppColors.outlineVariant, width: 2),
          ),
          child: Icon(
            _currentStep > step ? Icons.check : icon,
            color: isActive ? AppColors.card : (isDark ? Colors.white : AppColors.outline),
            size: 20,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
            color: isCurrent ? AppColors.goldDark : (isDark ? Colors.white60 : AppColors.outline),
          ),
        ),
      ],
    );
  }

  Widget _buildProductSummary() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).colorScheme.surface;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              widget.product.imageUrl,
              width: 70,
              height: 70,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 70,
                height: 70,
                color: AppColors.surfaceContainerHigh,
                child: const Icon(Icons.image_not_supported),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
                ),
                const SizedBox(height: 4),
                Text(
                  '${ktexPrice(widget.product.price)} × $_quantity',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.goldDark),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Text('Size: ', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.outline)),
                    Text(
                      _selectedColor != null ? '$_selectedSize, $_selectedColor' : _selectedSize,
                      style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: textColor),
                    ),
                    const SizedBox(width: 16),
                    const Text('Qty: ', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.outline)),
                    Text('$_quantity', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: textColor)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildShippingDetails();
      case 1:
        return _buildPaymentMethod();
      case 2:
        return _buildConfirmOrder();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildShippingDetails() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).colorScheme.surface;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Shipping Details',
            style: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: textColor),
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _nameController,
            label: 'Full Name',
            icon: Icons.person_outline,
            hintText: 'Enter your full name',
            textColor: textColor,
            cardColor: cardColor,
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter your name';
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _emailController,
            label: 'Email Address',
            icon: Icons.email_outlined,
            hintText: 'Enter your email',
            keyboardType: TextInputType.emailAddress,
            textColor: textColor,
            cardColor: cardColor,
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter your email';
              if (!value.contains('@')) return 'Please enter a valid email';
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildPhoneField(textColor, cardColor),
          const SizedBox(height: 12),
          _buildAddressFieldWithLocationPicker(textColor, cardColor),
          const SizedBox(height: 12),
          _buildCityFieldWithAreas(textColor, cardColor, mutedColor),
        ],
      ),
    );
  }

  Widget _buildCityFieldWithAreas(Color textColor, Color cardColor, Color mutedColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'City',
          style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            border: isDark ? Border.all(color: Colors.white.withOpacity(0.06)) : null,
            boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Column(
            children: [
              TextFormField(
                controller: _cityController,
                style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: textColor),
                onChanged: (value) {
                  _loadCityAreas(value);
                },
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter city';
                  return null;
                },
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.location_city_outlined, color: AppColors.goldDark),
                  hintText: 'Enter city (e.g., Islamabad, Lahore)',
                  hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, color: mutedColor.withOpacity(0.6)),
                  suffixIcon: _isLoadingAreas
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : _cityController.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      setState(() {
                        _cityController.clear();
                        _cityAreas = [];
                        _showAreasDropdown = false;
                      });
                    },
                  )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
              if (_showAreasDropdown && _cityAreas.isNotEmpty)
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[800] : Colors.white,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                    border: Border(
                      top: BorderSide(color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _cityAreas.length,
                    itemBuilder: (context, index) {
                      final area = _cityAreas[index];
                      return ListTile(
                        leading: const Icon(Icons.place, color: Colors.orange, size: 16),
                        title: Text(
                          area,
                          style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: textColor),
                        ),
                        onTap: () {
                          setState(() {
                            _cityController.text = area;
                            _cityAreas = [];
                            _showAreasDropdown = false;
                          });
                          FocusScope.of(context).unfocus();
                        },
                      );
                    },
                  ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Start typing city name to see popular areas',
          style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.outline),
        ),
      ],
    );
  }

  Widget _buildAddressFieldWithLocationPicker(Color textColor, Color cardColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Delivery Address',
          style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: isDark ? Border.all(color: Colors.white.withOpacity(0.06)) : null,
                  boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: TextFormField(
                  controller: _addressController,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: textColor),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Please enter your address';
                    return null;
                  },
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.location_on_outlined, color: AppColors.goldDark),
                    hintText: 'Enter your delivery address',
                    hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, color: mutedColor.withOpacity(0.6)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.gold.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold.withOpacity(0.3), width: 1),
              ),
              child: IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => LocationPickerScreen(
                        onLocationSelected: (address, city) {
                          setState(() {
                            _addressController.text = address;
                            _cityController.text = city;
                          });
                        },
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.location_on, color: AppColors.goldDark, size: 20),
                tooltip: 'Select location on map',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhoneField(Color textColor, Color cardColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Phone Number',
          style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: textColor),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter your phone number';
              final cleanNumber = value.replaceAll(RegExp(r'[^0-9+]'), '');
              if (!_isValidPhoneNumber(cleanNumber)) return 'Enter valid phone number (e.g., 03XX-XXXXXXX)';
              return null;
            },
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
              LengthLimitingTextInputFormatter(15),
            ],
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.goldDark),
              hintText: '03XX-XXXXXXX',
              hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, color: mutedColor.withOpacity(0.6)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant.withOpacity(0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant.withOpacity(0.3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.gold, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Format: 03XX-XXXXXXX (Pakistan)',
          style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.outline),
        ),
      ],
    );
  }

  bool _isValidPhoneNumber(String number) {
    String clean = number;
    if (clean.startsWith('+92')) clean = clean.substring(3);
    if (clean.length == 11 && clean.startsWith('03')) return true;
    if (clean.length == 10 && clean.startsWith('3')) return true;
    return false;
  }

  // ============================================================
  // PAYMENT METHOD, CONFIRM ORDER, AND OTHER METHODS
  // ============================================================
  Widget _buildPaymentMethod() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).colorScheme.surface;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Payment Method',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Select your preferred payment method',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            color: mutedColor,
          ),
        ),
        const SizedBox(height: 16),
        ..._paymentMethods.map((method) {
          final isSelected = _selectedPaymentMethod == method['id'];
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedPaymentMethod = method['id'];
                _showClaimCode = method['id'] == 'easypaisa' || method['id'] == 'jazzcash';
                if (method['id'] == 'cod') _removeImage();
              });
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.gold.withOpacity(0.1) : cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? AppColors.gold : (isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant.withOpacity(0.3)),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.gold.withOpacity(0.2) : AppColors.gold.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      method['icon'],
                      color: isSelected ? (method['color'] as Color) : mutedColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          method['name'],
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? textColor : mutedColor,
                          ),
                        ),
                        Text(
                          method['subtitle'] as String,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            color: AppColors.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    const Icon(
                      Icons.check_circle,
                      color: AppColors.goldDark,
                      size: 20,
                    ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        _buildAccountDetails(textColor, cardColor, mutedColor),
        if (isOnlinePayment) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.goldContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.gold.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.upload_file_outlined, color: AppColors.goldDark),
                    const SizedBox(width: 8),
                    Text(
                      'Upload Transaction Screenshot',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Upload screenshot of your payment transaction',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(height: 12),
                if (_screenshotBytes != null) ...[
                  Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(10),
                      image: DecorationImage(
                        image: MemoryImage(_screenshotBytes!),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        onPressed: _removeImage,
                        icon: const Icon(
                          Icons.close,
                          color: Colors.red,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      height: 100,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant.withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.cloud_upload_outlined,
                            size: 32,
                            color: AppColors.outline,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap to upload screenshot',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: mutedColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (isOnlinePayment) ...[
                  Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextFormField(
                      controller: _transactionIdController,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: textColor,
                      ),
                      validator: _validateTransactionId,
                      decoration: InputDecoration(
                        hintText: 'Transaction ID (optional)',
                        helperText: _selectedPaymentMethod == 'easypaisa'
                            ? 'Format: EPXXXXXXXXXX or 10-12 digits'
                            : _selectedPaymentMethod == 'jazzcash'
                            ? 'Format: JCXXXXXXXXXX or 10-12 digits'
                            : 'Format: BTXXXXXXXXXX or 8-16 digits',
                        helperStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: mutedColor,
                        ),
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: mutedColor.withOpacity(0.6),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        prefixIcon: const Icon(
                          Icons.confirmation_number_outlined,
                          color: AppColors.goldDark,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isDark ? [] : [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              VoucherField(
                applied: _voucher,
                onChanged: (v) => setState(() => _voucher = v),
              ),
              const Divider(height: 24),
              _buildPriceRow('Subtotal', ktexPrice(subtotal), textColor, mutedColor),
              const SizedBox(height: 8),
              _buildPriceRow(
                'Delivery Fee',
                isDeliveryFree ? 'FREE' : 'Rs. 300',
                textColor,
                mutedColor,
                color: isDeliveryFree ? AppColors.goldDark : null,
              ),
              if (isDeliveryFree) ...[
                const SizedBox(height: 4),
                const Text(
                  '🎉 Free delivery on orders above Rs. 10,000',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: AppColors.goldDark,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (discount > 0) ...[
                const SizedBox(height: 8),
                _buildPriceRow('Discount (${_voucher!.code})', '- ${ktexPrice(discount)}', textColor, mutedColor,
                    color: AppColors.success),
              ],
              const Divider(height: 24),
              _buildPriceRow(
                'Total',
                ktexPrice(totalPrice),
                textColor,
                mutedColor,
                isBold: true,
                isLarge: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Account details for the selected method, with a copy button.
  Widget _buildAccountDetails(Color textColor, Color cardColor, Color mutedColor) {
    final method = _currentMethod;
    final lines = (method['details'] as List).cast<String>();
    final copy = method['copy'] as String?;
    final color = method['color'] as Color;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedPaymentMethod == 'cod' ? 'Cash on Delivery' : 'Send payment to',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: textColor),
                ),
                const SizedBox(height: 6),
                ...lines.map((l) => Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(l, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: textColor)),
                    )),
                if (_selectedPaymentMethod != 'cod') ...[
                  const SizedBox(height: 6),
                  Text(
                    'Then upload the payment screenshot below.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: mutedColor),
                  ),
                ],
              ],
            ),
          ),
          if (copy != null)
            IconButton(
              tooltip: 'Copy',
              icon: Icon(Icons.copy_rounded, color: color, size: 20),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: copy));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Copied $copy'), duration: const Duration(seconds: 1)),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildConfirmOrder() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.gold.withOpacity(0.15),
                AppColors.goldContainer.withOpacity(0.5),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.gold.withOpacity(0.2),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.check_circle_outline, color: AppColors.goldDark),
                  SizedBox(width: 10),
                  Text(
                    'Order Summary',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildConfirmRow('Product', widget.product.name, textColor, mutedColor),
              const SizedBox(height: 6),
              _buildConfirmRow('Size', _selectedSize, textColor, mutedColor),
              if (_selectedColor != null) ...[
                const SizedBox(height: 6),
                _buildConfirmRow('Colour', _selectedColor!, textColor, mutedColor),
              ],
              const SizedBox(height: 6),
              _buildConfirmRow('Quantity', '$_quantity', textColor, mutedColor),
              const SizedBox(height: 6),
              _buildConfirmRow('Payment', _currentMethod['name'] as String, textColor, mutedColor),
              const SizedBox(height: 6),
              _buildConfirmRow('Delivery', isDeliveryFree ? 'Free' : 'Rs. 300', textColor, mutedColor),
              const SizedBox(height: 6),
              if (discount > 0) ...[
                _buildConfirmRow('Discount (${_voucher!.code})', '- ${ktexPrice(discount)}', textColor, mutedColor),
                const SizedBox(height: 6),
              ],
              if (_transactionIdController.text.isNotEmpty)
                _buildConfirmRow('Transaction ID', _transactionIdController.text, textColor, mutedColor),
              const Divider(height: 20),
              _buildConfirmRow(
                'Total Amount',
                ktexPrice(totalPrice),
                textColor,
                mutedColor,
                isBold: true,
                isLarge: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isDark ? [] : [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.gold.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.info_outline, color: AppColors.goldDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'By placing this order, you agree to our Terms & Conditions',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String label, String value, Color textColor, Color mutedColor,
      {bool isBold = false, bool isLarge = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: isLarge ? 16 : 14, fontWeight: isBold ? FontWeight.w700 : FontWeight.w400, color: isBold ? textColor : mutedColor)),
        Text(value, style: TextStyle(fontFamily: 'Inter', fontSize: isLarge ? 20 : 14, fontWeight: isBold ? FontWeight.w800 : FontWeight.w600, color: color ?? (isBold ? AppColors.goldDark : textColor))),
      ],
    );
  }

  Widget _buildConfirmRow(String label, String value, Color textColor, Color mutedColor,
      {bool isBold = false, bool isLarge = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: isLarge ? 14 : 13, fontWeight: isBold ? FontWeight.w700 : FontWeight.w400, color: mutedColor)),
        Text(value, style: TextStyle(fontFamily: 'Inter', fontSize: isLarge ? 16 : 13, fontWeight: isBold ? FontWeight.w700 : FontWeight.w500, color: isBold ? AppColors.goldDark : textColor)),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String hintText,
    required Color textColor,
    required Color cardColor,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: textColor)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            border: isDark ? Border.all(color: Colors.white.withOpacity(0.06)) : null,
            boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: textColor),
            validator: validator,
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: AppColors.goldDark),
              hintText: hintText,
              hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, color: mutedColor.withOpacity(0.6)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomButtons() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).colorScheme.surface;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (_currentStep > 0)
              Expanded(
                flex: 1,
                child: OutlinedButton(
                  onPressed: _prevStep,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(color: isDark ? Colors.white.withOpacity(0.2) : AppColors.outlineVariant.withOpacity(0.5)),
                  ),
                  child: Text('Back', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: textColor)),
                ),
              ),
            if (_currentStep > 0) const SizedBox(width: 12),
            Expanded(
              flex: _currentStep == 0 ? 1 : 2,
              child: ElevatedButton(
                onPressed: _isPlacing ? null : _nextStep,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.goldDark,
                  foregroundColor: AppColors.card,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _isPlacing ? 'Placing order...' : (_currentStep == 2 ? 'PLACE ORDER · ${ktexPrice(totalPrice).toUpperCase()}' : 'CONTINUE'),
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    if (_currentStep != 2) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}