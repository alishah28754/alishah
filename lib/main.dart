// lib/main.dart
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ktex_home/core/app_colors.dart';
import 'package:ktex_home/core/ktex_theme.dart';
import 'package:ktex_home/models/cart_model.dart';
import 'package:ktex_home/models/favourites_model.dart';
import 'package:ktex_home/navigation/main_navigation_shell.dart';
import 'package:ktex_home/firebase_options.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:ktex_home/providers/theme_provider.dart';
import 'package:ktex_home/models/order_model.dart';
import 'package:ktex_home/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Startup must never block the first screen. Before this fix, an error or a
  // very slow Firebase start here meant runApp() was never reached and the app
  // stayed on the logo splash forever. Every step below is wrapped in
  // try/catch with a time limit, so the app always opens.
  try {
    await dotenv.load().timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('.env not loaded: $e');
  }

  if (!kIsWeb) {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)
          .timeout(const Duration(seconds: 8));

      // Crashlytics: app ke crashes aur errors Firebase Console mein report hon.
      // Debug builds se report na jaye, sirf asal users (release) ke crashes.
      // Not awaited: it must not hold up the first screen.
      FirebaseCrashlytics.instance
          .setCrashlyticsCollectionEnabled(!kDebugMode)
          .catchError((_) {});

      // Flutter UI errors (grey/red screen wale)
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;

      // Baqi async errors (API calls, futures waghaira)
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    } catch (e) {
      // Firebase failed or took too long: open the app anyway.
      debugPrint('Firebase startup skipped: $e');
    }
  }

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      statusBarColor: Colors.transparent,
    ),
  );

  runApp(const KTexApp());
}

class KTexApp extends StatefulWidget {
  const KTexApp({super.key});

  @override
  State<KTexApp> createState() => _KTexAppState();
}

class _KTexAppState extends State<KTexApp> {
  late final CartModel _cart;
  late final FavouritesModel _favourites;
  late final OrderModel _orders;

  @override
  void initState() {
    super.initState();
    _cart = CartModel();
    _favourites = FavouritesModel();
    _orders = OrderModel();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeApp();
    });
  }

  Future<void> _initializeApp() async {
    try {
      await _loadOrders();
    } catch (e) {
      debugPrint('Orders init failed: $e');
    }

    // Let the customer see the shop first, then ask for notifications (once).
    await Future.delayed(const Duration(seconds: 3));
    await NotificationService.askOnce();
  }

  Future<void> _loadOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final userEmail = prefs.getString('userEmail');

    if (isLoggedIn && userEmail != null && userEmail.isNotEmpty) {
      await _orders.init(userId: userEmail);
    } else {
      await _orders.init(userId: 'guest');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider.value(value: _cart),
        ChangeNotifierProvider.value(value: _favourites),
        ChangeNotifierProvider.value(value: _orders),
      ],
      child: CartScope(
        cart: _cart,
        child: FavouritesScope(
          favourites: _favourites,
          child: Consumer<ThemeProvider>(
            builder: (context, themeProvider, child) {
              // Option A "Boutique" theme, matched to ktexstore.com
              final lightTheme = KtexTheme.light();

              final darkTheme = ThemeData(
                useMaterial3: true,
                fontFamily: kFont,
                brightness: Brightness.dark,
                scaffoldBackgroundColor: Colors.black,
                colorScheme: const ColorScheme.dark(
                  primary: AppColors.gold,
                  secondary: AppColors.goldDark,
                  surface: Color(0xFF1A1A1A),
                  background: Colors.black,
                  error: Colors.red,
                  onPrimary: Colors.black,
                  onSecondary: Colors.black,
                  onSurface: Colors.white,
                  onBackground: Colors.white,
                  onError: Colors.white,
                ),
                textTheme: const TextTheme(
                  displayLarge: TextStyle(color: Colors.white),
                  displayMedium: TextStyle(color: Colors.white),
                  displaySmall: TextStyle(color: Colors.white),
                  headlineLarge: TextStyle(color: Colors.white),
                  headlineMedium: TextStyle(color: Colors.white),
                  headlineSmall: TextStyle(color: Colors.white),
                  titleLarge: TextStyle(color: Colors.white),
                  titleMedium: TextStyle(color: Colors.white),
                  titleSmall: TextStyle(color: Colors.white),
                  bodyLarge: TextStyle(color: Colors.white),
                  bodyMedium: TextStyle(color: Colors.white),
                  bodySmall: TextStyle(color: Colors.white70),
                  labelLarge: TextStyle(color: Colors.white),
                  labelMedium: TextStyle(color: Colors.white),
                  labelSmall: TextStyle(color: Colors.white70),
                ),
              );

              return MaterialApp(
                title: 'KTEX',
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                darkTheme: darkTheme,
                themeMode: themeProvider.isDarkMode
                    ? ThemeMode.dark
                    : ThemeMode.light,
                home: const MainNavigationShell(),
              );
            },
          ),
        ),
      ),
    );
  }
}