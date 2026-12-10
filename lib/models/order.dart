class Order {
  final String id;
  final String orderNo;
  final String status;
  final double totalAmount;
  final DateTime orderDate;

  Order({
    required this.id,
    required this.orderNo,
    required this.status,
    required this.totalAmount,
    required this.orderDate,
  });
}
