// lib/widgets/voucher_field.dart
import 'package:flutter/material.dart';
import 'package:ktex_home/core/app_colors.dart';
import 'package:ktex_home/services/api_service.dart';
import 'package:ktex_home/widgets/ktex_ui.dart';

/// Discount code box for the two checkout screens.
/// The code is checked with the store's server; the server also applies the
/// discount to the order, so the app never decides the amount itself.
class VoucherField extends StatefulWidget {
  final Voucher? applied;
  final ValueChanged<Voucher?> onChanged;

  const VoucherField({super.key, required this.applied, required this.onChanged});

  @override
  State<VoucherField> createState() => _VoucherFieldState();
}

class _VoucherFieldState extends State<VoucherField> {
  final _controller = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final code = _controller.text.trim();
    if (code.isEmpty || _checking) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final voucher = await ApiService.instance.checkVoucher(code);
      if (!mounted) return;
      _controller.clear();
      setState(() => _checking = false);
      widget.onChanged(voucher);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e is ApiException && e.code == 'VOUCHER_REJECTED'
            ? e.message
            : 'Could not check the code. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final mutedColor = isDark ? Colors.white60 : AppColors.outline;
    final accent = isDark ? AppColors.gold : AppColors.goldDark;
    final voucher = widget.applied;

    if (voucher != null) {
      return Row(
        children: [
          Icon(Icons.local_offer_outlined, size: 20, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${voucher.code} applied: ${ktexPrice(voucher.amount)} off'
              '${voucher.firstOrderOnly ? ' (first order only)' : ''}',
              style: TextStyle(fontFamily: kFont, fontSize: 13, fontWeight: FontWeight.w600, color: textColor),
            ),
          ),
          TextButton(
            onPressed: () => widget.onChanged(null),
            child: Text('Remove', style: TextStyle(fontFamily: kFont, color: accent)),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _apply(),
            style: TextStyle(fontFamily: kFont, fontSize: 14, color: textColor),
            decoration: InputDecoration(
              labelText: 'Discount code',
              labelStyle: TextStyle(fontFamily: kFont, fontSize: 14, color: mutedColor),
              errorText: _error,
              errorMaxLines: 2,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: _checking ? null : _apply,
          style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
          child: _checking
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text('Apply', style: TextStyle(fontFamily: kFont, fontWeight: FontWeight.w700, color: accent)),
        ),
      ],
    );
  }
}
