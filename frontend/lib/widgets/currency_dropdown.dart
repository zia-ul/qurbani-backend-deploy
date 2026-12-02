import 'package:flutter/material.dart';
import '../theme/theme.dart';

/// Common currency selection dropdown usable across all roles (user, admin, etc.).
class CurrencyDropdown extends StatelessWidget {
  static const List<String> supportedCurrencies = [
    'INR',
    'USD',
    'AED',
    'SAR',
    'PKR',
    'GBP',
    'EUR',
  ];

  final String value;
  final ValueChanged<String> onChanged;
  final String labelText;

  const CurrencyDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.labelText = 'Currency',
  });

  @override
  Widget build(BuildContext context) {
    final current = supportedCurrencies.contains(value) ? value : 'INR';
    return DropdownButtonFormField<String>(
      initialValue: current,
      items: supportedCurrencies
          .map(
            (c) => DropdownMenuItem(
              value: c,
              child: Text(c, style: const TextStyle(color: Colors.black)),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
      decoration: InputDecoration(
        filled: true,
        fillColor: AppTheme.bgGradientEnd,
        labelText: labelText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    );
  }
}
