import 'package:flutter/material.dart';

/// K-TEX colours, matched to ktexstore.com (Option A "Boutique").
///
/// The original names (primary, gold, goldDark, ...) are kept so every
/// existing screen picks up the website palette without code changes.
class AppColors {
  // ---- Existing names, now on the website palette ----
  static const primary = Color(0xFF4A2C1A); // chocolate (was black)
  static const onPrimary = Color(0xFFFFFDF9);
  static const gold = Color(0xFFC9A24B);
  static const goldDark = Color(0xFF7E5A16);
  static const goldContainer = Color(0xFFE2C9A0);
  static const saleRed = Color(0xFFB3262E);
  static const onSaleRed = Color(0xFFFFFFFF);
  static const background = Color(0xFFF5EFE6); // cream page background
  static const surfaceContainerHigh = Color(0xFFEADFCB);
  static const outline = Color(0xFF6B655C);
  static const outlineVariant = Color(0xFFD8CBB4);

  // ---- New website tokens ----
  static const chocolate = Color(0xFF4A2C1A); // app bar, selected chips
  static const chocolateDark = Color(0xFF2A1B12); // sale banner, save badge
  static const ink = Color(0xFF141414); // main text
  static const card = Color(0xFFFFFDF9); // cards, bottom bars, inputs
  static const sand = Color(0xFFE2C9A0); // promo strip
  static const goldText = Color(0xFFA8772A); // italic serif accent words
  static const muted = Color(0xFF4E473E); // secondary text on cream
  static const border = Color(0xFFEADFCB); // card borders
  static const imageTint = Color(0xFFEFE6D8); // image placeholders
  static const success = Color(0xFF2E6B3A); // in stock, free delivery
}

const String kFont = 'Inter';
const String kSerifFont = 'Playfair Display';
