import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

// ── Safe numeric helpers ─────────────────────────────────────────────────────
double _toDouble(dynamic v) {
  if (v == null) return 0.0;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0.0;
}

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is double) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

class CseDashboardPage extends StatelessWidget {
  const CseDashboardPage({super.key});

  static const _primary = Color(0xFFFF6B35);

  // Update status for ALL items in an order
  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    try {
      // Get all items with this orderId
      final orderItems = await FirebaseFirestore.instance
          .collection('orders')
          .where('orderId', isEqualTo: orderId)
          .get();

      // Update each item in batch
      final batch = FirebaseFirestore.instance.batch();
      for (var doc in orderItems.docs) {
        batch.update(doc.reference, {'status': newStatus});
      }
      await batch.commit();

      // Send notification if status is Completed
      if (newStatus == "Completed") {
        final firstDoc = orderItems.docs.first;
        final data = firstDoc.data() as Map<String, dynamic>;
        final userId = data['userId'] ?? '';

        try {
          final response = await http.post(
            Uri.parse("https://orderease-backend-1.onrender.com/order-completed"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({
              "userId": userId,
              "orderId": orderId,
            }),
          );
          debugPrint("Notification: ${response.body}");
        } catch (e) {
          debugPrint("Error sending notification: $e");
        }
      }
    } catch (e) {
      debugPrint("Error updating order status: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    int getCrossAxisCount() {
      if (screenWidth < 600) return 2;
      if (screenWidth < 1000) return 3;
      return 4;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _primary,
        title: const Row(
          children: [
            Icon(Icons.restaurant_menu_rounded, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Text(
              "CSE Canteen Orders",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          const _MostLikedFoodsSection(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('orders')
                  .where('canteenType', whereIn: ['CSE', 'cse'])
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
                  );
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _emptyState("No CSE orders yet");
                }
                final orders = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return data['status'] != 'Delivered';
                }).toList();
                if (orders.isEmpty) {
                  return _emptyState("No active orders right now");
                }

                // Group by orderId
                final Map<String, List<QueryDocumentSnapshot>> groupedOrders = {};
                for (var doc in orders) {
                  final data = doc.data() as Map<String, dynamic>;
                  final orderId = data['orderId'] ?? 'Unknown';
                  groupedOrders.putIfAbsent(orderId, () => []).add(doc);
                }

                final orderIds = groupedOrders.keys.toList()
                  ..sort((a, b) {
                    final aTime = (groupedOrders[a]![0].data()
                    as Map<String, dynamic>)['createdAt'] as Timestamp?;
                    final bTime = (groupedOrders[b]![0].data()
                    as Map<String, dynamic>)['createdAt'] as Timestamp?;
                    if (aTime == null || bTime == null) return 0;
                    return bTime.compareTo(aTime);
                  });

                int totalActiveItems = 0;
                for (var id in orderIds) {
                  totalActiveItems += groupedOrders[id]!.length;
                }

                return Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: _primary.withOpacity(0.08),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          _summaryChip(
                            Icons.receipt_long_rounded,
                            "${orderIds.length} Orders",
                            _primary,
                          ),
                          const SizedBox(width: 10),
                          _summaryChip(
                            Icons.fastfood_rounded,
                            "$totalActiveItems Items",
                            Colors.orange.shade700,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
                        itemCount: orderIds.length,
                        itemBuilder: (context, index) {
                          final orderId = orderIds[index];
                          final orderItems = groupedOrders[orderId]!;
                          final firstData =
                          orderItems[0].data() as Map<String, dynamic>;
                          final email = firstData['userEmail'] ?? "Unknown";
                          final paymentMethod =
                              firstData['paymentMethod'] ?? "N/A";
                          final orderStatus =
                              firstData['status'] ?? "Pending";
                          final Timestamp? createdAt =
                          firstData['createdAt'] as Timestamp?;
                          final String orderTime = createdAt != null
                              ? DateFormat('dd MMM, hh:mm a')
                              .format(createdAt.toDate())
                              : '';

                          // Disable dropdown ONLY when status is 'Delivered'
                          final bool isOrderDelivered = orderStatus == "Delivered";

                          return Container(
                            margin: const EdgeInsets.only(bottom: 18),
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
                                // Order Header
                                Container(
                                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                                  decoration: BoxDecoration(
                                    color: _primary.withOpacity(0.06),
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(20)),
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Colors.orange.shade100,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(Icons.tag_rounded,
                                                    size: 14,
                                                    color: Color(0xFFFF6B35)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  orderId,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                    color: Color(0xFFFF6B35),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Icon(
                                                    Icons.mail_outline_rounded,
                                                    size: 12,
                                                    color:
                                                    Colors.grey.shade500),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    email,
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors
                                                            .grey.shade600),
                                                    overflow:
                                                    TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (orderTime.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  Icon(
                                                      Icons.access_time_rounded,
                                                      size: 12,
                                                      color:
                                                      Colors.grey.shade400),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    orderTime,
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: Colors
                                                            .grey.shade400),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      _paymentBadge(paymentMethod),
                                    ],
                                  ),
                                ),

                                // Order Level Status Dropdown
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: _primary.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.tune_rounded,
                                                size: 14, color: _primary),
                                            const SizedBox(width: 6),
                                            Text(
                                              "Order Status",
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: _primary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: isOrderDelivered
                                            ? Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                                color: Colors.green.shade200),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.check_circle_rounded,
                                                size: 16,
                                                color: Colors.green.shade700,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                "Delivered",
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.green.shade700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                            : Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                                color: Colors.orange.shade200),
                                          ),
                                          child: DropdownButtonHideUnderline(
                                            child: DropdownButton<String>(
                                              value: orderStatus,
                                              isExpanded: true,
                                              icon: Icon(
                                                Icons.arrow_drop_down,
                                                color: _primary,
                                              ),
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: _primary,
                                              ),
                                              items: const [
                                                DropdownMenuItem(
                                                    value: "Pending",
                                                    child: Text("Pending")),
                                                DropdownMenuItem(
                                                    value: "Preparing",
                                                    child: Text("Preparing")),
                                                DropdownMenuItem(
                                                    value: "Completed",
                                                    child: Text("Completed")),
                                                DropdownMenuItem(
                                                    value: "Delivered",
                                                    child: Text("Delivered")),
                                              ],
                                              onChanged: (newStatus) async {
                                                if (newStatus != null &&
                                                    newStatus != orderStatus) {
                                                  await _updateOrderStatus(
                                                      orderId, newStatus);
                                                }
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Items Grid
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: getCrossAxisCount(),
                                      crossAxisSpacing: 10,
                                      mainAxisSpacing: 10,
                                      childAspectRatio: 0.62,
                                    ),
                                    itemCount: orderItems.length,
                                    itemBuilder: (context, orderIndex) {
                                      final doc = orderItems[orderIndex];
                                      final data =
                                      doc.data() as Map<String, dynamic>;
                                      final String name =
                                          data['name'] ?? "Unknown";
                                      final int quantity = _toInt(data['quantity']);
                                      final double price = _toDouble(data['price']);
                                      final String image = data['image'] ?? "";
                                      final String itemPayment =
                                          data['paymentMethod'] ?? "N/A";
                                      Timestamp? timestamp = data['createdAt'];
                                      String time = "";
                                      if (timestamp != null) {
                                        time = DateFormat('dd MMM, hh:mm a')
                                            .format(timestamp.toDate());
                                      }

                                      // Item inherits order status
                                      final String displayStatus = orderStatus;
                                      Color statusColor;
                                      IconData statusIcon;
                                      if (displayStatus == "Completed") {
                                        statusColor = Colors.green.shade600;
                                        statusIcon = Icons.check_circle_rounded;
                                      } else if (displayStatus == "Preparing") {
                                        statusColor = Colors.blue.shade600;
                                        statusIcon = Icons.soup_kitchen_rounded;
                                      } else if (displayStatus == "Delivered") {
                                        statusColor = Colors.green.shade700;
                                        statusIcon = Icons.delivery_dining_rounded;
                                      } else if (displayStatus == "Cancelled") {
                                        statusColor = Colors.red.shade600;
                                        statusIcon = Icons.cancel_rounded;
                                      } else {
                                        statusColor = Colors.orange.shade600;
                                        statusIcon = Icons.access_time_rounded;
                                      }

                                      return Container(
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFF8F4),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                              color: Colors.orange.shade100),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(9),
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              ClipRRect(
                                                borderRadius:
                                                BorderRadius.circular(12),
                                                child: image.isNotEmpty
                                                    ? Image.network(
                                                  image,
                                                  height: 70,
                                                  width: double.infinity,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __,
                                                      ___) =>
                                                      _placeholderImage(),
                                                )
                                                    : _placeholderImage(),
                                              ),
                                              const SizedBox(height: 5),
                                              Text(
                                                name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                    color: Color(0xFF2D1A0E)),
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: _primary
                                                          .withOpacity(0.1),
                                                      borderRadius:
                                                      BorderRadius.circular(
                                                          5),
                                                    ),
                                                    child: Text(
                                                      "x$quantity",
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                        FontWeight.bold,
                                                        color: _primary,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    "₹${price.toStringAsFixed(0)}",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                      Colors.grey.shade700,
                                                      fontWeight:
                                                      FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              if (time.isNotEmpty)
                                                Text(
                                                  time,
                                                  style: TextStyle(
                                                      fontSize: 10,
                                                      color:
                                                      Colors.grey.shade400),
                                                ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  Icon(
                                                    _paymentIcon(itemPayment),
                                                    size: 11,
                                                    color:
                                                    _paymentColor(itemPayment),
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Expanded(
                                                    child: Text(
                                                      itemPayment,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: _paymentColor(
                                                            itemPayment),
                                                        fontWeight:
                                                        FontWeight.w600,
                                                      ),
                                                      overflow:
                                                      TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const Spacer(),
                                              // Status Badge for Item
                                              Container(
                                                width: double.infinity,
                                                alignment: Alignment.center,
                                                padding: const EdgeInsets.symmetric(
                                                    vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: statusColor
                                                      .withOpacity(0.1),
                                                  borderRadius:
                                                  BorderRadius.circular(8),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                                  children: [
                                                    Icon(statusIcon,
                                                        size: 13,
                                                        color: statusColor),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      displayStatus,
                                                      style: TextStyle(
                                                        color: statusColor,
                                                        fontWeight:
                                                        FontWeight.bold,
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentBadge(String method) {
    final color = _paymentColor(method);
    final icon = _paymentIcon(method);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(method,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Color _paymentColor(String method) {
    switch (method.toLowerCase()) {
      case 'upi':
        return Colors.deepPurple;
      case 'card':
        return Colors.blue.shade700;
      case 'cash on delivery':
        return Colors.orange.shade700;
      default:
        return Colors.grey.shade600;
    }
  }

  IconData _paymentIcon(String method) {
    switch (method.toLowerCase()) {
      case 'upi':
        return Icons.account_balance_wallet_rounded;
      case 'card':
        return Icons.credit_card_rounded;
      case 'cash on delivery':
        return Icons.money_rounded;
      default:
        return Icons.payment_rounded;
    }
  }

  Widget _summaryChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _emptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_outlined,
              size: 72, color: Colors.orange.shade200),
          const SizedBox(height: 14),
          Text(message,
              style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _placeholderImage() {
    return Container(
      height: 70,
      width: double.infinity,
      decoration: BoxDecoration(
          color: const Color(0xFFFFF0EA),
          borderRadius: BorderRadius.circular(12)),
      child: Icon(Icons.fastfood_rounded, size: 32, color: _primary),
    );
  }
}

// =============================================================================
// _MostLikedFoodsSection (with warm orange theme)
// =============================================================================
class _MostLikedFoodsSection extends StatelessWidget {
  const _MostLikedFoodsSection();

  static const _primary = Color(0xFFFF6B35);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('menu').snapshots(),
      builder: (context, menuSnap) {
        if (menuSnap.connectionState == ConnectionState.waiting) {
          return Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orange.shade100)),
            child: const Center(
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Color(0xFFFF6B35)),
              ),
            ),
          );
        }

        if (menuSnap.hasError) {
          debugPrint('_MostLikedFoodsSection error: ${menuSnap.error}');
          return const SizedBox.shrink();
        }

        if (!menuSnap.hasData || menuSnap.data!.docs.isEmpty) {
          debugPrint('_MostLikedFoodsSection: menu collection empty');
          return const SizedBox.shrink();
        }

        final cseDocs = menuSnap.data!.docs.where((d) {
          final data = d.data() as Map<String, dynamic>;
          final ct =
          (data['canteenType'] ?? '').toString().toLowerCase().trim();
          return ct == 'cse';
        }).toList();

        if (cseDocs.isEmpty) return const SizedBox.shrink();

        cseDocs.sort((a, b) {
          final aD = a.data() as Map<String, dynamic>;
          final bD = b.data() as Map<String, dynamic>;
          final aR = _toDouble(aD['averageRating']);
          final bR = _toDouble(bD['averageRating']);
          final rCmp = bR.compareTo(aR);
          if (rCmp != 0) return rCmp;
          return _toInt(bD['reviewCount'])
              .compareTo(_toInt(aD['reviewCount']));
        });

        final topDocs = cseDocs.take(10).toList();

        return Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.orange.shade100),
            boxShadow: [
              BoxShadow(
                  color: Colors.orange.withOpacity(0.07),
                  blurRadius: 14,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.emoji_events_rounded,
                          color: _primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Most Liked Foods",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF2D1A0E)),
                          ),
                          Text(
                            "Live · Based on customer reviews & ratings",
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Text('LIVE',
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade700,
                                  letterSpacing: 0.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _HeroBanner(doc: topDocs[0]),
              const SizedBox(height: 8),
              if (topDocs.length > 1)
                SizedBox(
                  height: 230,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    itemCount: topDocs.length - 1,
                    itemBuilder: (context, i) =>
                        _RankedCard(doc: topDocs[i + 1], rank: i + 2),
                  ),
                ),
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// #1 Hero Banner
// =============================================================================
class _HeroBanner extends StatelessWidget {
  final QueryDocumentSnapshot doc;
  const _HeroBanner({required this.doc});

  static const _primary = Color(0xFFFF6B35);

  Widget _stars(double rating, {double size = 16}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        if (rating >= i + 1) {
          return Icon(Icons.star_rounded, color: Colors.amber, size: size);
        } else if (rating > i) {
          return Icon(Icons.star_half_rounded,
              color: Colors.amber, size: size);
        } else {
          return Icon(Icons.star_outline_rounded,
              color: Colors.amber.withOpacity(0.4), size: size);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = doc.data() as Map<String, dynamic>;
    final String name = data['name'] ?? 'Unknown';
    final String image = data['image'] ?? '';
    final double avgRating = _toDouble(data['averageRating']);
    final int reviewCount = _toInt(data['reviewCount']);
    final double price = _toDouble(data['price']);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('menu')
          .doc(doc.id)
          .collection('reviews')
          .limit(5)
          .snapshots(),
      builder: (context, revSnap) {
        final comments = <String>[];

        if (revSnap.hasData && revSnap.data!.docs.isNotEmpty) {
          final sorted = List.of(revSnap.data!.docs);
          sorted.sort((a, b) {
            final aT =
            (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
            final bT =
            (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
            if (aT == null || bT == null) return 0;
            return bT.compareTo(aT);
          });
          for (var r in sorted) {
            final d = r.data() as Map<String, dynamic>;
            final c = (d['comment'] as String?)?.trim() ?? '';
            if (c.isNotEmpty) comments.add(c);
          }
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                SizedBox(
                  height: 175,
                  width: double.infinity,
                  child: image.isNotEmpty
                      ? Image.network(
                    image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: _primary.withOpacity(0.1),
                      child: Icon(Icons.fastfood_rounded,
                          size: 60, color: _primary),
                    ),
                  )
                      : Container(
                    color: _primary.withOpacity(0.1),
                    child: Icon(Icons.fastfood_rounded,
                        size: 60, color: _primary),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.82),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFB300),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.emoji_events_rounded,
                                      size: 13, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text('🏆 TOP RATED',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          letterSpacing: 0.5)),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.4)),
                              ),
                              child: Text('₹${price.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white)),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                    blurRadius: 6, color: Colors.black54)
                              ],
                            )),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            _stars(avgRating),
                            const SizedBox(width: 6),
                            Text(avgRating.toStringAsFixed(1),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.white)),
                            const SizedBox(width: 4),
                            Text(
                                '($reviewCount ${reviewCount == 1 ? 'review' : 'reviews'})',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.white70)),
                          ],
                        ),
                        if (comments.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: comments
                                .take(2)
                                .map((c) => _quoteChip(c))
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _quoteChip(String text) => Container(
    constraints: const BoxConstraints(maxWidth: 260),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.18),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.white.withOpacity(0.35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.format_quote_rounded,
            size: 11, color: Colors.white70),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 10,
                  fontStyle: FontStyle.italic,
                  color: Colors.white,
                  height: 1.3)),
        ),
      ],
    ),
  );
}

// =============================================================================
// Ranked Card (#2 onwards)
// =============================================================================
class _RankedCard extends StatelessWidget {
  final QueryDocumentSnapshot doc;
  final int rank;
  const _RankedCard({required this.doc, required this.rank});

  static const _primary = Color(0xFFFF6B35);

  Color get _color {
    if (rank == 2) return const Color(0xFFF39C12);
    if (rank == 3) return const Color(0xFFE67E22);
    return _primary;
  }

  IconData get _icon {
    if (rank == 2) return Icons.workspace_premium_rounded;
    if (rank == 3) return Icons.military_tech_rounded;
    return Icons.star_rounded;
  }

  String get _label {
    if (rank == 2) return '🥈 FAVOURITE';
    if (rank == 3) return '🥉 LOVED';
    return '#$rank';
  }

  Widget _stars(double rating) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(5, (i) {
      if (rating >= i + 1) {
        return Icon(Icons.star_rounded, color: Colors.amber, size: 12);
      } else if (rating > i) {
        return Icon(Icons.star_half_rounded,
            color: Colors.amber, size: 12);
      } else {
        return Icon(Icons.star_outline_rounded,
            color: Colors.amber.withOpacity(0.35), size: 12);
      }
    }),
  );

  @override
  Widget build(BuildContext context) {
    final data = doc.data() as Map<String, dynamic>;
    final String name = data['name'] ?? 'Unknown';
    final String image = data['image'] ?? '';
    final double avgRating = _toDouble(data['averageRating']);
    final int reviewCount = _toInt(data['reviewCount']);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('menu')
          .doc(doc.id)
          .collection('reviews')
          .limit(3)
          .snapshots(),
      builder: (context, revSnap) {
        String latestComment = '';

        if (revSnap.hasData && revSnap.data!.docs.isNotEmpty) {
          final sorted = List.of(revSnap.data!.docs);
          sorted.sort((a, b) {
            final aT =
            (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
            final bT =
            (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
            if (aT == null || bT == null) return 0;
            return bT.compareTo(aT);
          });
          final d = sorted.first.data() as Map<String, dynamic>;
          latestComment = (d['comment'] as String?)?.trim() ?? '';
        }

        return Container(
          width: 160,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8F4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.orange.shade100),
            boxShadow: [
              BoxShadow(
                  color: Colors.orange.withOpacity(0.07),
                  blurRadius: 8,
                  offset: const Offset(0, 2)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _color.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_icon, size: 11, color: _color),
                      const SizedBox(width: 4),
                      Text(_label,
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: _color,
                              letterSpacing: 0.3)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: image.isNotEmpty
                      ? Image.network(image,
                      height: 80,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _ph())
                      : _ph(),
                ),
              ),
              const SizedBox(height: 7),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(0xFF2D1A0E))),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    _stars(avgRating),
                    const SizedBox(width: 4),
                    Text(avgRating.toStringAsFixed(1),
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Icon(Icons.comment_outlined,
                        size: 10, color: Colors.grey.shade400),
                    const SizedBox(width: 3),
                    Text(
                        '$reviewCount ${reviewCount == 1 ? 'review' : 'reviews'}',
                        style: TextStyle(
                            fontSize: 9, color: Colors.grey.shade500)),
                  ],
                ),
              ),
              const Spacer(),
              if (latestComment.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0EA),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.format_quote_rounded,
                            size: 10, color: _primary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(latestComment,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 9,
                                  fontStyle: FontStyle.italic,
                                  color: Colors.grey.shade700,
                                  height: 1.4)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _ph() => Container(
    height: 80,
    width: double.infinity,
    decoration: BoxDecoration(
      color: const Color(0xFFFFF0EA),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(Icons.fastfood_rounded, size: 32, color: _primary),
  );
}