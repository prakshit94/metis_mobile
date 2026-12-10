import 'order_display.dart';

import 'package:flutter/material.dart';

/// Displays business fields from the order/customer activity API without exposing
/// persistence metadata or internal identifiers as product UI.
class OrderRecordDetails extends StatelessWidget {
  const OrderRecordDetails({super.key, required this.record});
  final Map<String, dynamic> record;
  List<Map> rows(dynamic value) =>
      value is List ? value.whereType<Map>().toList() : [];
  static const labels = {
    'order_no': 'Order number',
    'order_number': 'Order number',
    'status': 'Status',
    'order_date': 'Order date',
    'future_order_date': 'Scheduled date',
    'scheduled_confirmation_date': 'Confirmation scheduled',
    'confirmation_attempts': 'Confirmation attempts',
    'firstname': 'First name',
    'lastname': 'Last name',
    'name': 'Name',
    'phone': 'Phone',
    'company_name': 'Company',
    'description': 'Description',
    'notes': 'Notes',
    'amount': 'Amount',
    'balance_after': 'Balance after transaction',
    'type': 'Type',
    'direction': 'Direction',
    'duration_seconds': 'Call duration (seconds)',
    'total_amount': 'Subtotal',
    'tax_amount': 'Tax',
    'discount_amount': 'Discount',
    'net_amount': 'Order total',
    'wallet_amount_used': 'Wallet used',
    'cashback_earned': 'Cashback earned',
    'paid_amount': 'Paid',
    'total_paid': 'Paid',
    'due_amount': 'Due',
    'outstanding': 'Outstanding',
    'coupon_code': 'Coupon',
    'created_at': 'Recorded on',
    'complaints_count': 'Complaints',
    'open_complaints_count': 'Open complaints',
    'payment_status': 'Payment status',
    'tracking_no': 'Tracking number',
    'carrier_name': 'Carrier',
    'shipment_no': 'Shipment',
    'shipped_at': 'Shipped on',
    'delivered_at': 'Delivered on',
    'next_followup_date': 'Next follow-up',
    'delivery_attempts': 'Delivery attempts',
    'reschedule_reason': 'Reschedule reason',
    'event_name': 'Event',
    'location': 'Location',
    'occurred_at': 'Occurred on',
    'reason': 'Reason',
    'return_no': 'Return',
    'method': 'Payment method',
    'payment_method': 'Payment method',
    'reference': 'Reference',
    'invoice_no': 'Invoice',
    'invoice_number': 'Invoice',
    'number': 'Invoice',
    'invoice_date': 'Invoice date',
    'date': 'Date',
    'label': 'Label',
    'address_line_1': 'Address',
    'address_line_2': 'Address continued',
    'village_name': 'Village',
    'post_office': 'Post office',
    'taluka': 'Taluka',
    'district': 'District',
    'city': 'City',
    'state': 'State',
    'pincode': 'Pincode',
    'code': 'Code',
    'total_farmers_referred': 'Farmers referred',
    'total_referred_orders_placed': 'Referred orders',
    'total_referred_orders_delivered': 'Delivered referrals',
    'field_name': 'Field',
    'field_value': 'Value',
    'key': 'Field',
    'value': 'Value',
  };
  List<Widget> fields(Map data) => labels.entries
      .where(
        (e) =>
            data[e.key] != null &&
            data[e.key] is! Map &&
            data[e.key] is! List &&
            '${data[e.key]}'.isNotEmpty,
      )
      .map(
        (e) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.value,
                style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
              ),
              const SizedBox(height: 2),
              SelectableText(
                '${data[e.key]}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      )
      .toList();
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...fields(record),
      if (rows(record['items']).isNotEmpty) ...[
        const Divider(),
        Text('Products', style: Theme.of(context).textTheme.titleMedium),
        ...rows(record['items']).map(
          (item) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${item['product']?['name'] ?? 'Product #${item['product_id']}'}',
            ),
            subtitle: Text(
              '${item['quantity']} units${item['is_gift'] == true || item['is_gift'] == 1 ? ' • Gift' : ''}\nTax ₹${item['tax_amount'] ?? 0} • Discount ₹${item['discount_amount'] ?? 0}',
            ),
            trailing: Text('₹${item['total_amount'] ?? 0}'),
          ),
        ),
      ],
      for (final entry in {
        'Shipping address': 'shipping_address',
        'Billing address': 'billing_address',
        'Warehouse': 'warehouse',
        'Selected offer': 'selected_offer',
        'Applied offer': 'applied_offer',
        'Coupon': 'coupon',
        'Referrer': 'referrer',
        'Agent': 'agent',
        'Category': 'tag_l1',
        'Subject': 'tag_l2',
        'Outcome': 'tag_l3',
        'Invoice': 'invoice',
      }.entries)
        if (record[entry.value] is Map)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(entry.key),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (entry.value.endsWith('_address'))
                    Text(fullOrderAddress(record[entry.value] as Map))
                  else
                    ...fields(record[entry.value] as Map),
                  ...rows(record[entry.value]['payments']).expand(fields),
                ],
              ),
            ],
          ),
      for (final entry in {
        'Shipments': 'shipments',
        'Status history': 'status_logs',
        'Returns': 'order_returns',
        'Payments': 'payments',
        'Call details': 'metas',
      }.entries)
        if (rows(record[entry.value]).isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(entry.key),
            children: rows(record[entry.value])
                .map(
                  (r) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...fields(r),
                      ...rows(r['events']).expand(fields),
                      const Divider(),
                    ],
                  ),
                )
                .toList(),
          ),
    ],
  );
}
