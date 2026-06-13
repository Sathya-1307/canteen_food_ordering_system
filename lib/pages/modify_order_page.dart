import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ModifyOrderPage extends StatefulWidget {
  final String orderId;
  final double existingTotal;
  final String originalPaymentMethod;

  const ModifyOrderPage({
    super.key,
    required this.orderId,
    required this.existingTotal,
    required this.originalPaymentMethod,
  });

  @override
  State<ModifyOrderPage> createState() => _ModifyOrderPageState();
}

class _ModifyOrderPageState extends State<ModifyOrderPage> {
  final List<Map<String, dynamic>> _menuItems = [];
  final List<Map<String, dynamic>> _selectedItems = [];
  double _additionalTotal = 0;
  bool _isLoading = true;
  bool _isProcessing = false;
  String _selectedCanteen = 'cse';

  final Color _primary = const Color(0xFFFF6B35);

  @override
  void initState() {
    super.initState();
    _fetchMenu();
  }

  Future<void> _fetchMenu() async {
    setState(() => _isLoading = true);

    final collection = _selectedCanteen == 'cse' ? 'foods' : 'cafe_foods';

    final snapshot = await FirebaseFirestore.instance
        .collection(collection)
        .where('isAvailable', isEqualTo: true)
        .get();

    setState(() {
      _menuItems.clear();
      for (var doc in snapshot.docs) {
        final data = doc.data();
        _menuItems.add({
          'id': doc.id,
          'name': data['name'],
          'price': data['price'],
          'image': data['image'],
          'description': data['description'],
          'availableTime': data['availableTime'],
          'category': data['category'],
          'canteenType': _selectedCanteen,
          'quantity': 0,
        });
      }
      _isLoading = false;
    });
  }

  void _switchCanteen(String canteen) {
    if (_selectedCanteen == canteen) return;
    setState(() {
      _selectedCanteen = canteen;
      _menuItems.clear();
    });
    _fetchMenu();
  }

  void _updateQuantity(Map<String, dynamic> item, int delta) {
    setState(() {
      int newQty = (item['quantity'] ?? 0) + delta;
      if (newQty < 0) newQty = 0;
      item['quantity'] = newQty;
      _calculateTotal();
    });
  }

  void _calculateTotal() {
    _additionalTotal = 0;
    _selectedItems.clear();

    for (var item in _menuItems) {
      int qty = item['quantity'] ?? 0;
      if (qty > 0) {
        _selectedItems.add(item);
        double price = item['price'] ?? 0;
        _additionalTotal += price * qty;
      }
    }
  }

  int get _selectedItemsCount => _selectedItems.length;

  Future<void> _processAdditionalPayment() async {
    if (_selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select items to add')),
      );
      return;
    }

    final confirmed = await _showPaymentConfirmation();
    if (!confirmed) return;

    setState(() => _isProcessing = true);

    if (widget.originalPaymentMethod != 'Cash on Delivery') {
      await _processOnlinePayment();
    }

    await _addItemsToOrder();

    setState(() => _isProcessing = false);
  }

  Future<bool> _showPaymentConfirmation() async {
    final isCOD = widget.originalPaymentMethod == 'Cash on Delivery';

    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(
              isCOD ? Icons.money_rounded : Icons.payment_rounded,
              color: _primary,
            ),
            const SizedBox(width: 10),
            const Text('Additional Payment'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Original Payment:'),
                      Text(
                        widget.originalPaymentMethod,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Additional Amount:'),
                      Text(
                        '₹${_additionalTotal.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: _primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('New Total:'),
                      Text(
                        '₹${(widget.existingTotal + _additionalTotal).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (isCOD)
              const Text(
                'You will pay the additional amount in cash when picking up your order.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              )
            else
              const Text(
                'Additional amount will be charged using your saved payment method.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(isCOD ? 'Confirm COD' : 'Pay ₹${_additionalTotal.toStringAsFixed(2)}'),
          ),
        ],
      ),
    ) ?? false;
  }

  Future<void> _processOnlinePayment() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFFFF6B35)),
            const SizedBox(height: 16),
            Text(
              'Processing ${widget.originalPaymentMethod} payment...',
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ),
      ),
    );

    await Future.delayed(const Duration(seconds: 2));

    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _addItemsToOrder() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not logged in');

      final batch = FirebaseFirestore.instance.batch();

      final existingOrders = await FirebaseFirestore.instance
          .collection('orders')
          .where('orderId', isEqualTo: widget.orderId)
          .get();

      if (existingOrders.docs.isEmpty) {
        throw Exception('Order not found');
      }

      final DateTime paymentDateTime = DateTime.now();
      final String paymentTimeReadable = _formatDateTime(paymentDateTime);

      final String itemsList = _selectedItems.map((item) =>
      "• ${item['name']} x${item['quantity']} - ₹${(item['price'] * item['quantity']).toStringAsFixed(2)}"
      ).join('\n');

      for (var item in _selectedItems) {
        final orderRef = FirebaseFirestore.instance.collection('orders').doc();
        batch.set(orderRef, {
          'orderId': widget.orderId,
          'name': item['name'],
          'description': item['description'],
          'price': item['price'],
          'quantity': item['quantity'],
          'image': item['image'],
          'availableTime': item['availableTime'],
          'canteenType': item['canteenType'],
          'status': 'Pending',
          'userId': user.uid,
          'userEmail': user.email,
          'paymentMethod': widget.originalPaymentMethod,
          'createdAt': Timestamp.now(),
          'paymentTime': Timestamp.fromDate(paymentDateTime),
          'paymentTimeReadable': paymentTimeReadable,
          'isAdditionalItem': true,
          'addedToExistingOrder': true,
          'originalOrderId': widget.orderId,
        });
      }

      final firstOrderDoc = existingOrders.docs.first;
      batch.update(firstOrderDoc.reference, {
        'modifiedAt': Timestamp.now(),
        'hasAdditionalItems': true,
        'additionalTotal': FieldValue.increment(_additionalTotal),
        'additionalItemsCount': FieldValue.increment(_selectedItems.length),
      });

      await batch.commit();

      await _sendAdditionalItemsEmail(
        user.email!,
        widget.orderId,
        itemsList,
        _additionalTotal,
        widget.originalPaymentMethod,
        paymentTimeReadable,
      );

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
                SizedBox(width: 10),
                Text('Items Added!'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Added ${_selectedItems.length} item(s) to Order #${widget.orderId}'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Additional:'),
                          Text(
                            '₹${_additionalTotal.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const Divider(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('New Total:'),
                          Text(
                            '₹${(widget.existingTotal + _additionalTotal).toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: _primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Payment method: ${widget.originalPaymentMethod}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Future<void> _sendAdditionalItemsEmail(
      String email,
      String orderId,
      String items,
      double additionalTotal,
      String paymentMethod,
      String paymentTime,
      ) async {
    const serviceId = 'service_t5e6tim';
    const templateId = 'template_ji9ndj7';
    const publicKey = '9aLDI_nlsm_9CYutU';

    final url = Uri.parse('https://api.emailjs.com/api/v1.0/email/send');

    try {
      await http.post(
        url,
        headers: {
          'origin': 'http://localhost',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'service_id': serviceId,
          'template_id': templateId,
          'user_id': publicKey,
          'template_params': {
            'to_email': email,
            'order_id': orderId,
            'items': '🆕 ADDITIONAL ITEMS ADDED:\n$items',
            'total_price': additionalTotal.toStringAsFixed(2),
            'payment_method': '$paymentMethod (Additional)',
            'payment_time': paymentTime,
          }
        }),
      );
    } catch (e) {
      print('Email error: $e');
    }
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final hour = dt.hour > 12
        ? dt.hour - 12
        : dt.hour == 0
        ? 12
        : dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Modify Order', style: TextStyle(fontSize: 18)),
            Text(
              '#${widget.orderId}',
              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8)),
            ),
          ],
        ),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Current Total',
                  style: TextStyle(fontSize: 9, color: Colors.white.withOpacity(0.8)),
                ),
                Text(
                  '₹${widget.existingTotal.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Canteen Switcher
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _canteenToggle(
                    label: 'CSE Canteen',
                    icon: Icons.computer_rounded,
                    isSelected: _selectedCanteen == 'cse',
                    onTap: () => _switchCanteen('cse'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _canteenToggle(
                    label: 'Cafe',
                    icon: Icons.local_cafe_rounded,
                    isSelected: _selectedCanteen == 'cafe',
                    onTap: () => _switchCanteen('cafe'),
                  ),
                ),
              ],
            ),
          ),

          // Menu Items
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF6B35)))
                : _menuItems.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant_menu_rounded, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    'No items available',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _menuItems.length,
              itemBuilder: (context, index) {
                final item = _menuItems[index];
                final quantity = item['quantity'] ?? 0;
                final price = item['price'] ?? 0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: item['image'] != null && item['image'].toString().isNotEmpty
                              ? Image.network(
                            item['image'],
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _imagePlaceholder(),
                          )
                              : _imagePlaceholder(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['name'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '₹${price.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _primary,
                                ),
                              ),
                              if (item['availableTime'] != null)
                                Text(
                                  item['availableTime'],
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: _primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, size: 18),
                                onPressed: quantity > 0 ? () => _updateQuantity(item, -1) : null,
                                color: _primary,
                              ),
                              SizedBox(
                                width: 30,
                                child: Text(
                                  '$quantity',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add, size: 18),
                                onPressed: () => _updateQuantity(item, 1),
                                color: _primary,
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

          // Bottom Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Selected: $_selectedItemsCount item(s)',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Additional Amount',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                        Text(
                          '₹${_additionalTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Color(0xFFFF6B35),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: _isProcessing
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : const Icon(Icons.payment_rounded),
                    label: Text(
                      _isProcessing
                          ? 'Processing...'
                          : _selectedItemsCount > 0
                          ? 'Pay Additional ₹${_additionalTotal.toStringAsFixed(2)}'
                          : 'Select Items to Add',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    onPressed: _isProcessing || _selectedItemsCount == 0
                        ? null
                        : _processAdditionalPayment,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Payment will be processed using: ${widget.originalPaymentMethod}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _canteenToggle({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _primary.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _primary : Colors.grey.shade200,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? _primary : Colors.grey.shade500,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? _primary : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: _primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.fastfood_rounded, color: _primary, size: 30),
    );
  }
}