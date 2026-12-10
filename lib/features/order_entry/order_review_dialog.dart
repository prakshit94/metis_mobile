import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'order_display.dart';

class OrderReviewDialog extends StatelessWidget {
  const OrderReviewDialog({
    super.key,
    required this.quote,
    required this.products,
    required this.warehouse,
    required this.shippingAddress,
    required this.billingAddress,
    this.scheduledDate,
    this.offerNotEligible = false,
  });
  final Map<String, dynamic> quote;
  final List<Map<String, dynamic>> products;
  final String warehouse, shippingAddress, billingAddress;
  final String? scheduledDate;
  final bool offerNotEligible;
  double number(dynamic value) => double.tryParse('$value') ?? 0;
  String money(dynamic value) => '₹${number(value).toStringAsFixed(2)}';
  Widget amount(
    BuildContext context,
    String label,
    String key, {
    Color? color,
    bool strong = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              money(quote[key]),
              textAlign: TextAlign.right,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final items = (quote['items'] as List).whereType<Map>();
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primary.withAlpha(16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Text('Review your order')),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Primary amount is visible immediately, even for large carts on phones.
              Container(
                key: const ValueKey('final-payable'),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primary, AppTheme.primaryDark],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FINAL AMOUNT TO PAY',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          money(quote['payable']),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 32,
                          ),
                        ),
                      ),
                    ),
                    if (number(quote['total_discount']) > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'You save ${money(quote['total_discount'])}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (number(quote['wallet_amount_used']) > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'After ${money(quote['wallet_amount_used'])} from your wallet',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (offerNotEligible)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withAlpha(16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'The selected offer is not eligible for this cart. The totals below exclude that offer.',
                    style: TextStyle(color: AppTheme.warning),
                  ),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Delivery & billing'),
                subtitle: Text(warehouse),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Shipping',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Text(shippingAddress),
                          const SizedBox(height: 12),
                          Text(
                            'Billing',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Text(billingAddress),
                          if (scheduledDate != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                'Scheduled for $scheduledDate',
                                style: const TextStyle(
                                  color: AppTheme.info,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Products • ${items.length}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              ...items.map((item) {
                final product = products
                    .where((p) => '${p['id']}' == '${item['product_id']}')
                    .firstOrNull;
                final gift = item['is_gift'] == true || item['is_gift'] == 1;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (product != null) ...[
                        OrderProductImage(product: product, size: 44),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${product?['name'] ?? 'Product ${item['product_id']}'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${item['quantity']} units${gift ? ' • Gift' : ''}',
                              style: TextStyle(
                                color: gift
                                    ? AppTheme.success
                                    : AppTheme.secondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        money(item['total_amount']),
                        style: TextStyle(
                          color: gift ? AppTheme.success : AppTheme.dark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const Divider(height: 28),
              Text(
                'Price breakdown',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              amount(context, 'Subtotal', 'subtotal'),
              amount(context, 'Tax', 'tax_amount', color: AppTheme.secondary),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.success.withAlpha(14),
                  border: Border.all(color: AppTheme.success.withAlpha(35)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    amount(
                      context,
                      'Total discounts',
                      'total_discount',
                      color: AppTheme.success,
                      strong: true,
                    ),
                    for (final entry in {
                      'BOGO savings': 'bogo_discount',
                      'Order offer savings': 'order_discount_amount',
                      'Coupon savings': 'coupon_discount',
                    }.entries)
                      if (number(quote[entry.value]) > 0)
                        amount(
                          context,
                          entry.key,
                          entry.value,
                          color: AppTheme.success,
                        ),
                  ],
                ),
              ),
              if (number(quote['rounding_adjustment']) != 0)
                amount(
                  context,
                  'Rounding adjustment',
                  'rounding_adjustment',
                  color: AppTheme.secondary,
                ),
              amount(context, 'Order total', 'grand_total', strong: true),
              if (number(quote['wallet_amount_used']) > 0)
                amount(
                  context,
                  'Wallet used',
                  'wallet_amount_used',
                  color: AppTheme.info,
                ),
              if (number(quote['cashback_earned']) > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.info.withAlpha(12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: amount(
                    context,
                    'Cashback earned',
                    'cashback_earned',
                    color: AppTheme.info,
                  ),
                ),
              if (quote['wallet_balance_after'] != null)
                amount(
                  context,
                  'Wallet balance after',
                  'wallet_balance_after',
                  color: AppTheme.secondary,
                ),
              if (scheduledDate != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Scheduled for $scheduledDate',
                    style: const TextStyle(
                      color: AppTheme.info,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Edit order'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Place order'),
        ),
      ],
    );
  }
}
