import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Revenue Page  (with date-filter)
// ─────────────────────────────────────────────────────────────────────────────
class CseRevenuePage extends StatefulWidget {
  const CseRevenuePage({super.key});

  @override
  State<CseRevenuePage> createState() => _CseRevenuePageState();
}

class _CseRevenuePageState extends State<CseRevenuePage> {
  DateTime _selectedDate = DateTime.now();

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFFF6B35),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF1A1A2E),
            ),
            dialogBackgroundColor: Colors.white,
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFFF6B35),
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  void _goToPreviousDay() =>
      setState(() => _selectedDate = _selectedDate.subtract(const Duration(days: 1)));

  void _goToNextDay() {
    if (!_isToday(_selectedDate)) {
      setState(() => _selectedDate = _selectedDate.add(const Duration(days: 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final startOfDay =
    DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    final isToday = _isToday(_selectedDate);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF6B35),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Revenue', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('canteenType', whereIn: ['CSE', 'cse'])
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Color(0xFFFF6B35)));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _emptyRevenue();
          }

          final allDocs = snapshot.data!.docs;
          final selectedDayDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final ts = data['createdAt'] as Timestamp?;
            if (ts == null) return false;
            final dt = ts.toDate();
            return dt.isAfter(startOfDay) && dt.isBefore(endOfDay);
          }).toList();

          double dayRevenue = 0;
          int dayOrders = 0;
          int dayItems = 0;
          final Map<String, double> paymentBreakdown = {
            'UPI': 0,
            'Card': 0,
            'Cash on Delivery': 0,
          };
          final Map<String, _ItemStat> itemStats = {};
          final Set<String> orderIds = {};

          for (var doc in selectedDayDocs) {
            final data = doc.data() as Map<String, dynamic>;
            final status = data['status'] ?? '';
            if (status == 'Cancelled') continue;
            final price = (data['price'] ?? 0).toDouble();
            final qty = (data['quantity'] ?? 1) as int;
            final method = data['paymentMethod'] ?? 'Unknown';
            final name = data['name'] ?? 'Unknown';
            final orderId = data['orderId'] ?? '';
            dayRevenue += price * qty;
            dayItems += qty;
            orderIds.add(orderId);
            if (paymentBreakdown.containsKey(method)) {
              paymentBreakdown[method] = paymentBreakdown[method]! + price * qty;
            }
            if (itemStats.containsKey(name)) {
              itemStats[name]!.qty += qty;
              itemStats[name]!.revenue += price * qty;
            } else {
              itemStats[name] = _ItemStat(qty: qty, revenue: price * qty);
            }
          }
          dayOrders = orderIds.length;

          double allTimeRevenue = 0;
          for (var doc in allDocs) {
            final data = doc.data() as Map<String, dynamic>;
            if ((data['status'] ?? '') == 'Cancelled') continue;
            final price = (data['price'] ?? 0).toDouble();
            final qty = (data['quantity'] ?? 1) as int;
            allTimeRevenue += price * qty;
          }

          final sortedItems = itemStats.entries.toList()
            ..sort((a, b) => b.value.revenue.compareTo(a.value.revenue));

          final String dateStr = DateFormat('dd MMMM yyyy').format(_selectedDate);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2))
                    ],
                  ),
                  child: Row(
                    children: [
                      _navArrowButton(
                          icon: Icons.chevron_left_rounded,
                          onTap: _goToPreviousDay,
                          enabled: true),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _pickDate(context),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.calendar_today_rounded,
                                      size: 14, color: Color(0xFFFF6B35)),
                                  const SizedBox(width: 6),
                                  Text(dateStr,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Color(0xFF1A1A2E))),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isToday ? "Today  •  Tap to change" : "Tap to change date",
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _navArrowButton(
                          icon: Icons.chevron_right_rounded,
                          onTap: _goToNextDay,
                          enabled: !isToday),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: isToday ? Colors.green.shade50 : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: isToday
                                ? Colors.green.shade200
                                : Colors.grey.shade300),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isToday ? Icons.circle : Icons.history_rounded,
                            size: 8,
                            color: isToday
                                ? Colors.green.shade600
                                : Colors.grey.shade500,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isToday ? "Live" : "Historical",
                            style: TextStyle(
                                fontSize: 11,
                                color: isToday
                                    ? Colors.green.shade700
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _summaryCard(
                      isToday ? "Today's Revenue" : "Day Revenue",
                      "₹${dayRevenue.toStringAsFixed(2)}",
                      Icons.currency_rupee_rounded,
                      const Color(0xFFFF6B35),
                      const Color(0xFFFFF0EA),
                    ),
                    const SizedBox(width: 10),
                    _summaryCard(
                      "All-Time Revenue",
                      "₹${allTimeRevenue.toStringAsFixed(2)}",
                      Icons.bar_chart_rounded,
                      Colors.purple.shade600,
                      Colors.purple.shade50,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _summaryCard(
                      isToday ? "Today's Orders" : "Day Orders",
                      "$dayOrders",
                      Icons.receipt_rounded,
                      Colors.blue.shade600,
                      Colors.blue.shade50,
                    ),
                    const SizedBox(width: 10),
                    _summaryCard(
                      "Items Sold",
                      "$dayItems",
                      Icons.fastfood_rounded,
                      Colors.teal.shade600,
                      Colors.teal.shade50,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (selectedDayDocs.isEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      children: [
                        Icon(Icons.bar_chart_rounded,
                            size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          "No orders on ${DateFormat('dd MMM yyyy').format(_selectedDate)}",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  _sectionTitle('Payment Breakdown', Icons.payment_rounded, Colors.indigo),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2))
                      ],
                    ),
                    child: Column(
                      children: [
                        _paymentRow('UPI', Icons.account_balance_wallet_rounded,
                            Colors.deepPurple, paymentBreakdown['UPI']!, dayRevenue),
                        Divider(height: 1, color: Colors.grey.shade100, indent: 16, endIndent: 16),
                        _paymentRow('Card', Icons.credit_card_rounded,
                            Colors.blue.shade700, paymentBreakdown['Card']!, dayRevenue),
                        Divider(height: 1, color: Colors.grey.shade100, indent: 16, endIndent: 16),
                        _paymentRow('Cash on Delivery', Icons.money_rounded,
                            Colors.orange.shade700, paymentBreakdown['Cash on Delivery']!, dayRevenue),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _sectionTitle('Top Selling Items', Icons.trending_up_rounded, Colors.green.shade700),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2))
                      ],
                    ),
                    child: Column(
                      children: sortedItems.take(5).toList().asMap().entries.map((entry) {
                        final i = entry.key;
                        final name = entry.value.key;
                        final stat = entry.value.value;
                        final totalLen = sortedItems.length > 5 ? 5 : sortedItems.length;
                        final isLast = i == totalLen - 1;
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28, height: 28,
                                    decoration: BoxDecoration(
                                      color: i == 0
                                          ? Colors.amber.shade100
                                          : i == 1
                                          ? Colors.grey.shade200
                                          : Colors.orange.shade50,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text("${i + 1}",
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: i == 0
                                                  ? Colors.amber.shade700
                                                  : Colors.grey.shade600)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600, fontSize: 13)),
                                        Text("${stat.qty} item${stat.qty > 1 ? 's' : ''} sold",
                                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                                      ],
                                    ),
                                  ),
                                  Text("₹${stat.revenue.toStringAsFixed(2)}",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Color(0xFFFF6B35))),
                                ],
                              ),
                            ),
                            if (!isLast)
                              Divider(
                                  height: 1,
                                  color: Colors.grey.shade100,
                                  indent: 16,
                                  endIndent: 16),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _navArrowButton(
      {required IconData icon, required VoidCallback onTap, required bool enabled}) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: enabled
              ? const Color(0xFFFF6B35).withOpacity(0.08)
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon,
            color: enabled ? const Color(0xFFFF6B35) : Colors.grey.shade300, size: 22),
      ),
    );
  }

  Widget _summaryCard(
      String label, String value, IconData icon, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(height: 10),
            Text(value,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Text(title,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _paymentRow(
      String method, IconData icon, Color color, double amount, double total) {
    final pct = total > 0 ? (amount / total * 100) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(method,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct / 100,
                    minHeight: 5,
                    backgroundColor: Colors.grey.shade100,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text("₹${amount.toStringAsFixed(2)}",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text("${pct.toStringAsFixed(1)}%",
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyRevenue() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bar_chart_rounded, size: 72, color: Colors.grey.shade300),
          const SizedBox(height: 14),
          Text("No revenue data yet",
              style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade400,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _ItemStat {
  int qty;
  double revenue;
  _ItemStat({required this.qty, required this.revenue});
}