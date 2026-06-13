import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'cse_food_list_page.dart';
import 'cafe_food_list_page.dart';
import 'food_detail_page.dart';

class MyOrdersPage extends StatelessWidget {
  const MyOrdersPage({super.key});

  void _openCse(BuildContext context, String orderId, String paymentMethod) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CseFoodListPage(
          orderId: orderId,
          existingPaymentMethod: paymentMethod,
        ),
      ),
    );
  }

  void _openCafe(BuildContext context, String orderId, String paymentMethod) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CafeFoodListPage(
          orderId: orderId,
          existingPaymentMethod: paymentMethod,
        ),
      ),
    );
  }

  String _getPaymentMethodFromOrder(List<QueryDocumentSnapshot> orderItems) {
    for (var doc in orderItems) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['paymentMethod'] != null && data['paymentMethod'].toString().isNotEmpty) {
        return data['paymentMethod'];
      }
    }
    return 'Cash on Delivery';
  }

  Widget _getPaymentMethodIcon(String paymentMethod) {
    switch (paymentMethod) {
      case 'UPI':
        return Icon(Icons.account_balance_wallet_rounded, size: 12, color: Colors.deepPurple);
      case 'Card':
        return Icon(Icons.credit_card_rounded, size: 12, color: Colors.blue.shade700);
      case 'Cash on Delivery':
        return Icon(Icons.money_rounded, size: 12, color: Colors.orange.shade700);
      default:
        return Icon(Icons.payment_rounded, size: 12, color: Colors.grey.shade500);
    }
  }

  Future<void> _openFoodDetail(
      BuildContext context, Map<String, dynamic> orderItemData) async {
    final String name = orderItemData['name'] ?? '';
    final String canteenType = orderItemData['canteenType'] ?? 'cse';
    final String collection = canteenType == 'cafe' ? 'cafe_foods' : 'foods';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
      ),
    );

    try {
      final snap = await FirebaseFirestore.instance
          .collection(collection)
          .where('name', isEqualTo: name)
          .limit(1)
          .get();

      if (context.mounted) Navigator.pop(context);

      if (snap.docs.isNotEmpty) {
        final doc = snap.docs.first;
        if (context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  FoodDetailPage(foodData: doc.data(), foodId: doc.id),
            ),
          );
        }
      } else {
        if (context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  FoodDetailPage(foodData: orderItemData, foodId: ''),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
    }
  }

  void _showCanteenDialog(BuildContext context, String orderId, List<QueryDocumentSnapshot> orderItems) {
    final paymentMethod = _getPaymentMethodFromOrder(orderItems);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Add Items From",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            _canteenOption(
              label: "CSE Canteen",
              sub: "Main canteen food items",
              icon: Icons.computer_rounded,
              color: const Color(0xFFFF6B35),
              onTap: () {
                Navigator.pop(context);
                _openCse(context, orderId, paymentMethod);
              },
            ),
            const SizedBox(height: 10),
            _canteenOption(
              label: "Cafe",
              sub: "Snacks, juices & drinks",
              icon: Icons.local_cafe_rounded,
              color: const Color(0xFFE07B1A),
              onTap: () {
                Navigator.pop(context);
                _openCafe(context, orderId, paymentMethod);
              },
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  static Widget _canteenOption({
    required String label,
    required String sub,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: color.withOpacity(0.25)),
          borderRadius: BorderRadius.circular(14),
          color: color.withOpacity(0.05),
        ),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: color)),
                  const SizedBox(height: 2),
                  Text(sub,
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey.shade500)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: color, size: 20),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _statusConfig(String status) {
    switch (status) {
      case "Completed":
        return {'color': const Color(0xFF2ECC71), 'icon': Icons.check_circle_rounded};
      case "Preparing":
        return {'color': Colors.blue, 'icon': Icons.soup_kitchen_rounded};
      case "Cancelled":
        return {'color': Colors.red, 'icon': Icons.cancel_rounded};
      case "Delivered":
        return {'color': Colors.teal, 'icon': Icons.delivery_dining_rounded};
      default:
        return {'color': const Color(0xFFFF6B35), 'icon': Icons.access_time_rounded};
    }
  }

  Future<void> _cancelOrder(
      BuildContext context, List<QueryDocumentSnapshot> orderItems) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cancel Order',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text('Are you sure you want to cancel this order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('No', style: TextStyle(color: Colors.grey.shade600)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Cancel',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      for (var doc in orderItems) {
        await FirebaseFirestore.instance
            .collection('orders')
            .doc(doc.id)
            .update({'status': 'Cancelled'});
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Order cancelled',
                style: TextStyle(fontWeight: FontWeight.w600)),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text("User not logged in")));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 130,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: const Color(0xFFFF6B35),
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Container(
                color: const Color(0xFFFF6B35),
                child: Stack(
                  children: [
                    Positioned(
                      right: -40, top: -40,
                      child: Container(
                        width: 200, height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.06),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -30, bottom: 0,
                      child: Container(
                        width: 120, height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.06),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 70, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text("My Orders",
                              style: TextStyle(
                                  fontSize: 24,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.receipt_long_rounded,
                                    size: 12,
                                    color: Colors.white.withOpacity(0.9)),
                                const SizedBox(width: 5),
                                Text("Your order history",
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.white.withOpacity(0.9),
                                        fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('orders')
                .where('userEmail', isEqualTo: user.email)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
                  ),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 72, color: Colors.orange.shade200),
                        const SizedBox(height: 14),
                        const Text("No orders yet",
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.black54)),
                        const SizedBox(height: 6),
                        Text("Your order history will appear here",
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade500)),
                      ],
                    ),
                  ),
                );
              }

              final orders = snapshot.data!.docs;
              final Map<String, List<QueryDocumentSnapshot>> grouped = {};
              for (var doc in orders) {
                final data = doc.data() as Map<String, dynamic>;
                final orderId = data['orderId'] ?? 'Unknown';
                grouped.putIfAbsent(orderId, () => []).add(doc);
              }

              final orderIds = grouped.keys.toList()
                ..sort((a, b) {
                  final aTime = (grouped[a]![0].data()
                  as Map<String, dynamic>)['createdAt'] as Timestamp?;
                  final bTime = (grouped[b]![0].data()
                  as Map<String, dynamic>)['createdAt'] as Timestamp?;
                  if (aTime == null || bTime == null) return 0;
                  return bTime.compareTo(aTime);
                });

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (context, index) {
                      final orderId = orderIds[index];
                      final orderItems = grouped[orderId]!;
                      final firstData =
                      orderItems[0].data() as Map<String, dynamic>;
                      final String status = firstData['status'] ?? "Pending";
                      final statusCfg = _statusConfig(status);
                      final Color statusColor = statusCfg['color'];
                      final IconData statusIcon = statusCfg['icon'];

                      final String paymentMethod = _getPaymentMethodFromOrder(orderItems);

                      final Set<String> canteens = {};
                      for (var doc in orderItems) {
                        final d = doc.data() as Map<String, dynamic>;
                        if (d['canteenType'] != null) canteens.add(d['canteenType']);
                      }

                      final Timestamp? ts = firstData['createdAt'];
                      final String formattedTime = ts != null
                          ? DateFormat('dd MMM yyyy  •  hh:mm a')
                          .format(ts.toDate())
                          : 'Unknown';

                      double total = 0;
                      for (var doc in orderItems) {
                        final d = doc.data() as Map<String, dynamic>;
                        total += ((d['quantity'] ?? 0) as int) *
                            ((d['price'] ?? 0) as num).toDouble();
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.orange.shade100),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.orange.withOpacity(0.07),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          orderId,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: Color(0xFFFF6B35),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          formattedTime,
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade500),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                          color: statusColor.withOpacity(0.25)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(statusIcon,
                                            size: 11, color: statusColor),
                                        const SizedBox(width: 4),
                                        Text(
                                          status,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: statusColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Canteen tags row - fixed with wrapping
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  ...canteens.map((c) {
                                    final isCse = c == 'cse';
                                    final tagColor = isCse
                                        ? const Color(0xFFFF6B35)
                                        : const Color(0xFFE07B1A);
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: tagColor.withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                            color: tagColor.withOpacity(0.25)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isCse
                                                ? Icons.computer_rounded
                                                : Icons.local_cafe_rounded,
                                            size: 10,
                                            color: tagColor,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            isCse ? "CSE" : "Cafe",
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: tagColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _getPaymentMethodIcon(paymentMethod),
                                        const SizedBox(width: 3),
                                        Text(
                                          paymentMethod.length > 12
                                              ? paymentMethod.substring(0, 10) + '...'
                                              : paymentMethod,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (firstData['hasAdditionalItems'] == true)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: Colors.blue.shade200),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.add_circle_rounded,
                                              size: 10, color: Colors.blue),
                                          SizedBox(width: 3),
                                          Text(
                                            "Modified",
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.blue,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  const SizedBox(width: 1),
                                ],
                              ),
                            ),
                            Divider(height: 1, color: Colors.orange.shade50),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                              child: Column(
                                children: orderItems.map((doc) {
                                  final d = doc.data() as Map<String, dynamic>;
                                  final String name = d['name'] ?? 'Unknown';
                                  final int qty = d['quantity'] ?? 1;
                                  final double price =
                                  (d['price'] ?? 0).toDouble();
                                  final String image = d['image'] ?? '';
                                  final bool isAdditional = d['isAdditionalItem'] ?? false;

                                  return InkWell(
                                    onTap: () => _openFoodDetail(context, d),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(10),
                                            child: image.isNotEmpty
                                                ? Image.network(
                                              image,
                                              width: 48, height: 48,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _imgPlaceholder(48),
                                            )
                                                : _imgPlaceholder(48),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        name,
                                                        style: const TextStyle(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.w600,
                                                            color: Color(0xFF2D1A0E)),
                                                      ),
                                                    ),
                                                    if (isAdditional)
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: Colors.orange.shade50,
                                                          borderRadius: BorderRadius.circular(4),
                                                          border: Border.all(color: Colors.orange.shade200),
                                                        ),
                                                        child: const Text(
                                                          "Later",
                                                          style: TextStyle(
                                                            fontSize: 8,
                                                            fontWeight: FontWeight.w500,
                                                            color: Color(0xFFFF6B35),
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  "Tap to view details",
                                                  style: TextStyle(
                                                      fontSize: 10,
                                                      color: Colors.orange.shade300),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            "$qty × ₹${price.toStringAsFixed(0)}",
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade500),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: 52,
                                            child: Text(
                                              "₹${(price * qty).toStringAsFixed(0)}",
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFFFF6B35)),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(Icons.chevron_right_rounded,
                                              size: 16,
                                              color: Colors.orange.shade200),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            Divider(height: 1, color: Colors.orange.shade50),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Order Total",
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade500,
                                          fontWeight: FontWeight.w500)),
                                  Text(
                                    "₹${total.toStringAsFixed(2)}",
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFFF6B35)),
                                  ),
                                ],
                              ),
                            ),
                            if (status == "Pending") ...[
                              Divider(height: 1, color: Colors.orange.shade50),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            _cancelOrder(context, orderItems),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                              color: Colors.red.shade300),
                                          foregroundColor: Colors.red,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                              BorderRadius.circular(12)),
                                        ),
                                        child: const Text("Cancel",
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600)),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 2,
                                      child: ElevatedButton.icon(
                                        icon: const Icon(Icons.add_rounded,
                                            size: 15),
                                        label: const Text("Add Items",
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600)),
                                        onPressed: () => _showCanteenDialog(
                                            context, orderId, orderItems),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                          const Color(0xFFFF6B35),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                              BorderRadius.circular(12)),
                                          elevation: 0,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ] else
                              const SizedBox(height: 4),
                          ],
                        ),
                      );
                    },
                    childCount: orderIds.length,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static Widget _imgPlaceholder(double size) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(Icons.fastfood_rounded,
          color: const Color(0xFFFF6B35), size: size * 0.5),
    );
  }
}