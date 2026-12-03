import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Per-environment configuration for the KTEX app.
///
/// The backend API base URL is resolved in this order:
///   1. `--dart-define=API_URL=...` (compile-time)
///   2. `API_URL` in the `.env` file (debug builds use any value; release
///      builds only accept an https:// URL, so a leftover LAN IP like
///      192.168.x.x can never make the Play Store build hang on startup)
///   3. The live K-TEX API (same backend as https://www.ktexstore.com)
class Environment {
  static const String development = 'development';
  static const String staging = 'staging';
  static const String production = 'production';

  /// Website backend (Express + MongoDB on Hostinger) — same data as ktexstore.com.
  static const String liveApiUrl =
      'https://blue-snail-546431.hostingersite.com/api';

  static const String current = String.fromEnvironment(
    'ENV',
    defaultValue: production,
  );

  static bool get isDevelopment => current == development;
  static bool get isStaging => current == staging;
  static bool get isProduction => current == production;

  static const String _fromEnvironment = String.fromEnvironment('API_URL');

  /// The backend API root URL (no trailing slash), e.g. https://api.ktexstore.com/api
  static String get apiBaseUrl {
    final fromDefine = _fromEnvironment.trim();
    if (fromDefine.isNotEmpty) return _strip(fromDefine);

    if (dotenv.isInitialized) {
      var fromFile = dotenv.env['API_URL']?.trim() ?? '';
      if (fromFile.isNotEmpty) {
        if (!fromFile.contains('://')) fromFile = 'http://$fromFile';
        // Release builds: ignore non-https values (local dev servers).
        if (!kReleaseMode || fromFile.startsWith('https://')) {
          return _strip(fromFile);
        }
      }
    }

    return liveApiUrl;
  }

  /// Removes trailing slashes and makes sure the URL ends with `/api`
  /// (so both https://api.ktexstore.com and https://api.ktexstore.com/api work).
  static String _strip(String url) {
    final clean = url.replaceFirst(RegExp(r'/+$'), '');
    return clean.endsWith('/api') ? clean : '$clean/api';
  }
}
