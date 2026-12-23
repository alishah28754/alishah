// lib/widgets/ktex_ui.dart
//
// Option A "Boutique" building blocks, matched to ktexstore.com.
// Every widget takes plain values (strings, numbers, callbacks), so it can be
// dropped into any screen without changing the models or the API code.
import 'package:flutter/material.dart';
import 'package:ktex_home/core/app_colors.dart';

/// Delivery rules, same as ktexstore.com: FREE above Rs. 10,000, else Rs. 300.
const int kFreeDeliveryThreshold = 10000;
const int kDeliveryFee = 300;

/// "Rs. 6,500"
String ktexPrice(num value) {
  final digits = value.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return 'Rs. $buf';
}

/// Thin sand-coloured strip above the app bar.
class KtexPromoStrip extends StatelessWidget {
  final String text;
  const KtexPromoStrip({
    super.key,
    this.text = 'Free delivery above Rs. 10,000 · Cash on Delivery',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      width: double.infinity,
      color: AppColors.sand,
      alignment: Alignment.center,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: kFont,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF3A2214),
        ),
      ),
    );
  }
}

/// Chocolate app bar with the K-TEX wordmark, like the website header.
/// Use as `appBar: KtexAppBar(...)` or place directly in a Column.
class KtexAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback? onBack;
  final String? title;
  final VoidCallback? onSearch;
  final VoidCallback? onWishlist;
  final VoidCallback? onCart;
  final VoidCallback? onProfile;
  final int cartCount;

  const KtexAppBar({
    super.key,
    this.onBack,
    this.title,
    this.onSearch,
    this.onWishlist,
    this.onCart,
    this.onProfile,
    this.cartCount = 0,
  });

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    return Container(
      color: AppColors.chocolate,
      padding: EdgeInsets.only(top: topInset),
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Back',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: AppColors.card),
              )
            else
              const SizedBox(width: 16),
            if (title != null)
              Expanded(
                child: Text(
                  title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: kSerifFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: AppColors.card,
                  ),
                ),
              )
            else
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'K',
                        style: TextStyle(
                          fontFamily: kSerifFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: AppColors.chocolate,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'K-TEX',
                      style: TextStyle(
                        fontFamily: kSerifFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 21,
                        letterSpacing: 3.2,
                        color: AppColors.card,
                      ),
                    ),
                  ],
                ),
              ),
            if (onSearch != null)
              IconButton(
                tooltip: 'Search',
                onPressed: onSearch,
                icon: const Icon(Icons.search, color: AppColors.background),
              ),
            if (onWishlist != null)
              IconButton(
                tooltip: 'Wishlist',
                onPressed: onWishlist,
                icon: const Icon(Icons.favorite_border, color: AppColors.background),
              ),
            if (onCart != null)
              IconButton(
                tooltip: cartCount > 0 ? 'Cart, $cartCount items' : 'Cart',
                onPressed: onCart,
                icon: Badge(
                  isLabelVisible: cartCount > 0,
                  backgroundColor: AppColors.gold,
                  textColor: AppColors.chocolateDark,
                  label: Text('$cartCount'),
                  child: const Icon(Icons.shopping_bag_outlined, color: AppColors.background),
                ),
              ),
            if (onProfile != null)
              IconButton(
                tooltip: 'Profile',
                onPressed: onProfile,
                icon: const Icon(Icons.person_outline, color: AppColors.background),
              ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// "New *Arrivals*": serif title with an italic gold word.
class KtexSerifTitle extends StatelessWidget {
  final String text;
  final String? italic;
  final double fontSize;
  final Color color;
  const KtexSerifTitle(
    this.text, {
    super.key,
    this.italic,
    this.fontSize = 22,
    this.color = AppColors.ink,
  });

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontFamily: kSerifFont,
          fontWeight: FontWeight.w700,
          fontSize: fontSize,
          height: 1.15,
          color: color,
        ),
        children: [
          TextSpan(text: text),
          if (italic != null)
            TextSpan(
              text: ' $italic',
              style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.goldText),
            ),
        ],
      ),
    );
  }
}

/// Section title with a "View all" link on the right.
class KtexSectionHeader extends StatelessWidget {
  final String title;
  final String? italic;
  final VoidCallback? onViewAll;
  final String viewAllLabel;
  const KtexSectionHeader({
    super.key,
    required this.title,
    this.italic,
    this.onViewAll,
    this.viewAllLabel = 'View all',
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: KtexSerifTitle(title, italic: italic)),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            child: Text(viewAllLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

/// Dark "Winter Sale" card from the home screen.
class KtexSaleBanner extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? italic;
  final String subtitle;
  final String ctaLabel;
  final VoidCallback? onTap;
  const KtexSaleBanner({
    super.key,
    this.eyebrow = 'WINTER SALE LIVE',
    this.title = 'Hoodies &',
    this.italic = 'Sweatshirts',
    this.subtitle = 'Up to 30% off',
    this.ctaLabel = 'Shop now',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.chocolateDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: AppColors.sand,
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: const TextStyle(
                fontFamily: kSerifFont,
                fontWeight: FontWeight.w700,
                fontSize: 26,
                height: 1.15,
                color: AppColors.card,
              ),
              children: [
                TextSpan(text: title),
                if (italic != null)
                  TextSpan(
                    text: ' $italic',
                    style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.sand),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.border)),
              ),
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  onPressed: onTap,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.background,
                    foregroundColor: AppColors.chocolateDark,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  child: Text(ctaLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Alpha / Aura / Kids / Sale pills. The item named "Sale" is shown in red.
class KtexBrandChips extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  const KtexBrandChips({
    super.key,
    this.labels = const ['Alpha', 'Aura', 'Kids', 'Sale'],
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final selected = i == selectedIndex;
          final isSale = labels[i].toLowerCase() == 'sale';
          return Material(
            color: selected ? AppColors.chocolate : AppColors.card,
            shape: StadiumBorder(
              side: selected ? BorderSide.none : const BorderSide(color: AppColors.outlineVariant),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onSelected(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Center(
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected || isSale ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? AppColors.card
                          : (isSale ? AppColors.saleRed : AppColors.ink),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Rs. 6,500  ~~9,500~~"
class KtexPrice extends StatelessWidget {
  final num price;
  final num? comparePrice;
  final double fontSize;
  final bool serif;
  const KtexPrice({
    super.key,
    required this.price,
    this.comparePrice,
    this.fontSize = 13,
    this.serif = false,
  });

  @override
  Widget build(BuildContext context) {
    final showCompare = comparePrice != null && comparePrice! > price;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          ktexPrice(price),
          style: TextStyle(
            fontFamily: serif ? kSerifFont : kFont,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        if (showCompare)
          Text(
            ktexPrice(comparePrice!),
            style: TextStyle(
              fontSize: fontSize * 0.75,
              color: AppColors.outline,
              decoration: TextDecoration.lineThrough,
            ),
          ),
      ],
    );
  }
}

/// "SAVE RS. 3,000 · 32% OFF" dark pill.
class KtexSaveBadge extends StatelessWidget {
  final num price;
  final num comparePrice;
  const KtexSaveBadge({super.key, required this.price, required this.comparePrice});

  @override
  Widget build(BuildContext context) {
    if (comparePrice <= price) return const SizedBox.shrink();
    final save = comparePrice - price;
    final pct = ((save / comparePrice) * 100).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.chocolateDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'SAVE ${ktexPrice(save).toUpperCase()} · $pct% OFF',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: AppColors.sand,
        ),
      ),
    );
  }
}

/// White product card with image, name and price (home grid, lists).
class KtexProductCard extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final num price;
  final num? comparePrice;
  final VoidCallback? onTap;
  final double imageHeight;
  const KtexProductCard({
    super.key,
    required this.name,
    required this.price,
    this.imageUrl,
    this.comparePrice,
    this.onTap,
    this.imageHeight = 150,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: imageHeight,
              child: (imageUrl == null || imageUrl!.isEmpty)
                  ? const ColoredBox(color: AppColors.imageTint)
                  : Image.network(
                      imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.imageTint),
                      loadingBuilder: (context, child, progress) =>
                          progress == null ? child : const ColoredBox(color: AppColors.imageTint),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  KtexPrice(price: price, comparePrice: comparePrice),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White rounded box with a thin border (delivery info, summaries).
class KtexInfoBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const KtexInfoBox({super.key, required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// One line of an order summary: "Subtotal ........ Rs. 12,499"
class KtexSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;
  const KtexSummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final size = bold ? 16.0 : 14.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: size,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: bold ? AppColors.ink : AppColors.muted,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: size,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor ?? AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Sticky bottom bar: one or two full-width buttons
/// (e.g. ADD TO CART + BUY NOW · COD, or CHECKOUT · RS. 12,499).
class KtexBottomActions extends StatelessWidget {
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  const KtexBottomActions({
    super.key,
    required this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (secondaryLabel != null) ...[
              Expanded(
                child: OutlinedButton(onPressed: onSecondary, child: Text(secondaryLabel!.toUpperCase())),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: ElevatedButton(onPressed: onPrimary, child: Text(primaryLabel.toUpperCase())),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Add Rs. 3,500 more for FREE delivery" box, as on the website's product page.
class KtexDeliveryInfo extends StatelessWidget {
  final num orderTotal;
  const KtexDeliveryInfo({super.key, required this.orderTotal});

  @override
  Widget build(BuildContext context) {
    final remaining = kFreeDeliveryThreshold - orderTotal;
    return KtexInfoBox(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            remaining > 0
                ? 'Add ${ktexPrice(remaining)} more for FREE delivery'
                : 'This order gets FREE delivery',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: remaining > 0 ? AppColors.goldDark : AppColors.success,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Delivered in 2–4 working days · Cash on Delivery (COD ${ktexPrice(kDeliveryFee)})',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// Free-delivery progress line for the cart (fills up to Rs. 10,000).
class KtexFreeDeliveryBar extends StatelessWidget {
  final num total;
  const KtexFreeDeliveryBar({super.key, required this.total});

  @override
  Widget build(BuildContext context) {
    final remaining = kFreeDeliveryThreshold - total;
    final progress = (total / kFreeDeliveryThreshold).clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          remaining > 0
              ? 'Add ${ktexPrice(remaining)} more for FREE delivery'
              : "You've unlocked FREE delivery",
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: remaining > 0 ? AppColors.goldDark : AppColors.success,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: AppColors.border,
            color: AppColors.goldDark,
          ),
        ),
      ],
    );
  }
}
