import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class CafeDashboardPage extends StatelessWidget {
  const CafeDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    /// ✅ RESPONSIVE GRID COLUMNS
    int getCrossAxisCount() {
      if (screenWidth < 600) return 2;
      if (screenWidth < 1000) return 3;
      return 4;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Cafe Orders"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        /// ✅ REMOVE STRICT FILTER, FETCH ALL ORDERS
        stream: FirebaseFirestore.instance
            .collection('orders')
            .snapshots(),
        builder: (context, snapshot) {

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No Cafe orders yet"));
          }

          final allDocs = snapshot.data!.docs;

          /// ✅ FILTER CASE-INSENSITIVE (Cafe / cafe)
          final filteredDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final type = (data['canteenType'] ?? '')
                .toString()
                .toLowerCase();
            return type == 'cafe';
          }).toList();

          if (filteredDocs.isEmpty) {
            return const Center(child: Text("No Cafe orders yet"));
          }

          /// ✅ GROUP BY ORDER ID
          final Map<String, List<QueryDocumentSnapshot>> groupedOrders = {};

          for (var doc in filteredDocs) {
            final data = doc.data() as Map<String, dynamic>;

            /// Skip delivered items
            if (data['status'] == 'Delivered') continue;

            final orderId = data['orderId'] ?? 'Unknown';
            groupedOrders.putIfAbsent(orderId, () => []).add(doc);
          }

          if (groupedOrders.isEmpty) {
            return const Center(child: Text("No active orders"));
          }

          /// ✅ SORT BY LATEST
          final orderIds = groupedOrders.keys.toList()
            ..sort((a, b) {
              final aTime = (groupedOrders[a]![0].data()
              as Map<String, dynamic>)['createdAt'] as Timestamp?;
              final bTime = (groupedOrders[b]![0].data()
              as Map<String, dynamic>)['createdAt'] as Timestamp?;

              if (aTime == null || bTime == null) return 0;
              return bTime.compareTo(aTime);
            });

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: orderIds.length,
            itemBuilder: (context, index) {

              final orderId = orderIds[index];
              final orderItems = groupedOrders[orderId]!;

              final firstData =
              orderItems[0].data() as Map<String, dynamic>;
              final email = firstData['userEmail'] ?? "Unknown";

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  /// 🔥 HEADER
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                        Text(
                          "Order ID: $orderId",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Colors.blue,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          email,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.deepOrange,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  /// 📦 RESPONSIVE GRID
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: getCrossAxisCount(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: orderItems.length,
                    itemBuilder: (context, orderIndex) {

                      final doc = orderItems[orderIndex];
                      final data = doc.data() as Map<String, dynamic>;

                      String name = data['name'] ?? "Unknown";
                      int quantity = data['quantity'] ?? 0;
                      double price = (data['price'] ?? 0).toDouble();
                      String status = data['status'] ?? "Pending";
                      String image = data['image'] ?? "";

                      Timestamp? timestamp = data['createdAt'];

                      String time = "Unknown";
                      if (timestamp != null) {
                        time = DateFormat('dd MMM, hh:mm a')
                            .format(timestamp.toDate());
                      }

                      /// ✅ STATUS COLOR
                      Color statusColor;
                      if (status == "Completed") {
                        statusColor = Colors.green;
                      } else if (status == "Preparing") {
                        statusColor = Colors.blue;
                      } else if (status == "Cancelled") {
                        statusColor = Colors.red;
                      } else {
                        statusColor = Colors.orange;
                      }

                      return Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [

                              /// IMAGE
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: image.isNotEmpty
                                    ? Image.network(
                                  image,
                                  height: 90,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _placeholderImage(),
                                )
                                    : _placeholderImage(),
                              ),

                              const SizedBox(height: 6),

                              /// NAME
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              Text(
                                "Qty: $quantity • ₹$price",
                                style: const TextStyle(fontSize: 12),
                              ),

                              Text(
                                time,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),

                              const Spacer(),

                              /// STATUS CONTROL
                              SizedBox(
                                height: 40,
                                child: status == "Completed" ||
                                    status == "Cancelled"
                                    ? Center(
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                                    : DropdownButtonFormField<String>(
                                  value: status,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    border: OutlineInputBorder(),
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
                                        newStatus != status) {
                                      await FirebaseFirestore.instance
                                          .collection('orders')
                                          .doc(doc.id)
                                          .update({
                                        'status': newStatus
                                      });
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const Divider(height: 25),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _placeholderImage() {
    return Container(
      height: 90,
      width: double.infinity,
      color: Colors.grey.shade200,
      child: const Icon(Icons.fastfood,
          size: 35, color: Colors.grey),
    );
  }
}