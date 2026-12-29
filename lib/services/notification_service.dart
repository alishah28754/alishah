// lib/services/notification_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Push notifications (new collections, sales), sent from Firebase Console >
/// Messaging. Android shows them by itself while the app is closed or in the
/// background; nothing is shown while the app is open on screen.
class NotificationService {
  static const _kEnabled = 'notificationsEnabled';
  static const _kAsked = 'notificationsAsked';

  /// Android 13+ delivers nothing until the user allows notifications, so ask
  /// once, after the first screen is visible. Later it can be changed in Settings.
  static Future<void> askOnce() async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kAsked) ?? false) return;
      if (!(prefs.getBool(_kEnabled) ?? true)) return;
      await FirebaseMessaging.instance.requestPermission();
      await prefs.setBool(_kAsked, true);
    } catch (e) {
      debugPrint('Notification permission not asked: $e');
    }
  }

  /// Settings switch. Returns whether notifications are really on now:
  /// turning on fails when the user has blocked them in the phone settings.
  static Future<bool> setNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    var on = enabled;
    if (!kIsWeb) {
      try {
        final messaging = FirebaseMessaging.instance;
        if (enabled) {
          final settings = await messaging.requestPermission();
          on = settings.authorizationStatus != AuthorizationStatus.denied;
          if (on) {
            await messaging.setAutoInitEnabled(true);
            await messaging.getToken();
          }
        } else {
          // Without a token Firebase cannot reach this phone.
          await messaging.setAutoInitEnabled(false);
          await messaging.deleteToken();
        }
      } catch (e) {
        debugPrint('Notification setting not changed: $e');
        return getNotificationsEnabled();
      }
    }
    await prefs.setBool(_kEnabled, on);
    return on;
  }

  /// On only if the switch is on and the phone allows it.
  static Future<bool> getNotificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_kEnabled) ?? true)) return false;
    if (kIsWeb) return true;
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus != AuthorizationStatus.denied;
    } catch (_) {
      return true;
    }
  }
}
