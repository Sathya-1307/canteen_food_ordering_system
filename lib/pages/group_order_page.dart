import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GroupOrderPage extends StatefulWidget {
  final String groupId;
  final String canteenType;

  const GroupOrderPage({
    super.key,
    required this.groupId,
    required this.canteenType,
  });

  @override
  State<GroupOrderPage> createState() => _GroupOrderPageState();
}

class _GroupOrderPageState extends State<GroupOrderPage> {
  final Map<String, int> _quantities = {};
  final List<Map<String, dynamic>> _menuItems = [];
  bool _isLoading = true;

  final Color _primary = const Color(0xFFFF6B35);

  @override
  void initState() {
    super.initState();
    _fetchMenu();
  }

  Future<void> _fetchMenu() async {
    setState(() => _isLoading = true);

    final collection = widget.canteenType == 'cse' ? 'foods' : 'cafe_foods';

    final snapshot = await FirebaseFirestore.instance
        .collection(collection)
        .where('isAvailable', isEqualTo: true)
        .get();

    setState(() {
      _menuItems.clear();
      for (var doc in snapshot.docs) {
        final data = doc.data();

        // ✅ FIX: Convert price to double properly
        double priceValue = 0;
        if (data['price'] is int) {
          priceValue = (data['price'] as int).toDouble();
        } else if (data['price'] is double) {
          priceValue = data['price'] as double;
        } else if (data['price'] is String) {
          priceValue = double.tryParse(data['price'] as String) ?? 0;
        } else {
          priceValue = (data['price'] ?? 0).toDouble();
        }

        _menuItems.add({
          'id': doc.id,
          'name': data['name'] ?? 'Unknown',
          'price': priceValue,
          'image': data['image'] ?? '',
          'description': data['description'] ?? '',
          'availableTime': data['availableTime'] ?? '',
          'category': data['category'] ?? 'Food',
          'quantity': 0,
        });
        _quantities[doc.id] = 0;
      }
      _isLoading = false;
    });
  }

  void _updateQuantity(Map<String, dynamic> item, int delta) {
    setState(() {
      int newQty = (_quantities[item['id']] ?? 0) + delta;
      if (newQty < 0) newQty = 0;
      _quantities[item['id']] = newQty;
      item['quantity'] = newQty;
    });
  }

  int get _selectedItemsCount {
    return _quantities.values.where((qty) => qty > 0).length;
  }

  double get _totalAmount {
    double total = 0;
    for (var item in _menuItems) {
      int qty = _quantities[item['id']] ?? 0;
      double price = item['price'] is int
          ? (item['price'] as int).toDouble()
          : (item['price'] as double? ?? 0);
      total += price * qty;
    }
    return total;
  }

  Future<void> _addToGroupOrder() async {
    if (_selectedItemsCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select items to add')),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to continue')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final selectedItems = _menuItems.where((item) => (_quantities[item['id']] ?? 0) > 0).toList();

      final groupDoc = await FirebaseFirestore.instance
          .collection('dining_groups')
          .doc(widget.groupId)
          .get();

      if (!groupDoc.exists) throw Exception('Group not found');

      final groupData = groupDoc.data()!;
      final currentItems = Map<String, dynamic>.from(groupData['items'] ?? {});
      final currentMembers = Map<String, dynamic>.from(groupData['members'] ?? {});

      for (var item in selectedItems) {
        final itemId = item['id'];
        final quantity = _quantities[itemId] ?? 0;
        final price = item['price'] is int
            ? (item['price'] as int).toDouble()
            : (item['price'] as double? ?? 0);

        if (currentItems.containsKey(itemId)) {
          currentItems[itemId]['quantity'] = (currentItems[itemId]['quantity'] ?? 0) + quantity;
          if (!currentItems[itemId].containsKey('users')) {
            currentItems[itemId]['users'] = {};
          }
          currentItems[itemId]['users'][user.uid] = (currentItems[itemId]['users'][user.uid] ?? 0) + quantity;
        } else {
          currentItems[itemId] = {
            'name': item['name'],
            'price': price,
            'quantity': quantity,
            'users': {user.uid: quantity},
          };
        }
      }

      if (currentMembers.containsKey(user.uid)) {
        final userItems = List<String>.from(currentMembers[user.uid]['items'] ?? []);
        for (var item in selectedItems) {
          userItems.add('${item['name']} x${_quantities[item['id']]}');
        }
        currentMembers[user.uid]['items'] = userItems;
        currentMembers[user.uid]['amount'] = (currentMembers[user.uid]['amount'] ?? 0) + _totalAmount;
      }

      final newTotalAmount = (groupData['totalAmount'] ?? 0) + _totalAmount;

      await FirebaseFirestore.instance
          .collection('dining_groups')
          .doc(widget.groupId)
          .update({
        'items': currentItems,
        'members': currentMembers,
        'totalAmount': newTotalAmount,
      });

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.green),
                SizedBox(width: 8),
                Text('Added to Group Order!'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Added ${_selectedItemsCount} item(s) to group order'),
                const SizedBox(height: 8),
                Text(
                  'Your contribution: ₹${_totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add to Group Order', style: TextStyle(fontSize: 18)),
            Text(
              'Your items will be added to group',
              style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.8)),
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
                  'Selected',
                  style: TextStyle(fontSize: 9, color: Colors.white.withOpacity(0.8)),
                ),
                Text(
                  '$_selectedItemsCount',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _menuItems.length,
              itemBuilder: (context, index) {
                final item = _menuItems[index];
                final quantity = _quantities[item['id']] ?? 0;
                final price = item['price'] is int
                    ? (item['price'] as int).toDouble()
                    : (item['price'] as double? ?? 0);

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
                          'Your Contribution',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                        Text(
                          '₹${_totalAmount.toStringAsFixed(2)}',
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
                    icon: const Icon(Icons.group_add_rounded),
                    label: Text(
                      _selectedItemsCount > 0
                          ? 'Add to Group Order (₹${_totalAmount.toStringAsFixed(2)})'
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
                    onPressed: _selectedItemsCount == 0 ? null : _addToGroupOrder,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Everyone adds their items. Total will be split as per group settings.',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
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