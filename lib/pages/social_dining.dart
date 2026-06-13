import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'cse_food_list_page.dart';
import 'cafe_food_list_page.dart';
import 'add_cart.dart';

// ============================================================
// Create Group Page
// ============================================================
class CreateDiningGroupPage extends StatefulWidget {
  const CreateDiningGroupPage({super.key});

  @override
  State<CreateDiningGroupPage> createState() => _CreateDiningGroupPageState();
}

class _CreateDiningGroupPageState extends State<CreateDiningGroupPage> {
  String _selectedCanteen = 'cse';
  String _selectedSplitType = 'equally';
  bool _isCreating = false;
  final Color _primary = const Color(0xFFFF6B35);

  Future<void> _createGroup() async {
    setState(() => _isCreating = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to create a group')),
        );
        return;
      }

      final String groupId = DateTime.now().millisecondsSinceEpoch.toString();
      final String groupCode = _generateGroupCode();

      final groupData = {
        'groupId': groupId,
        'groupCode': groupCode,
        'createdBy': user.uid,
        'creatorName': user.displayName ?? user.email?.split('@')[0] ?? 'User',
        'canteenType': _selectedCanteen,
        'createdAt': Timestamp.now(),
        'status': 'active',
        'splitType': _selectedSplitType,
        'totalAmount': 0,
        'members': {
          user.uid: {
            'name': user.displayName ?? user.email?.split('@')[0] ?? 'User',
            'email': user.email,
            'joinedAt': Timestamp.now(),
            'items': [],
            'amount': 0,
          }
        },
        'cartItems': [],
        'isPaid': false,
      };

      await FirebaseFirestore.instance
          .collection('dining_groups')
          .doc(groupId)
          .set(groupData);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DiningGroupDetailPage(
              groupId: groupId,
              groupCode: groupCode,
              isCreator: true,
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isCreating = false);
    }
  }

  String _generateGroupCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789';
    final random = Random();
    return String.fromCharCodes(
        Iterable.generate(6, (_) => chars.codeUnitAt(random.nextInt(chars.length)))
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: const Text('Create Dining Group'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.groups_rounded, color: Colors.blue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Dine Together, Save Together!',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Create a group, share the code with friends, and order together',
                          style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Select Canteen',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _canteenOption(
                    label: 'CSE Canteen',
                    icon: Icons.computer_rounded,
                    isSelected: _selectedCanteen == 'cse',
                    onTap: () => setState(() => _selectedCanteen = 'cse'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _canteenOption(
                    label: 'Cafe',
                    icon: Icons.local_cafe_rounded,
                    isSelected: _selectedCanteen == 'cafe',
                    onTap: () => setState(() => _selectedCanteen = 'cafe'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Bill Split Method',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _splitOption(
                    label: 'Split Equally',
                    icon: Icons.equalizer_rounded,
                    description: 'Everyone pays equally',
                    isSelected: _selectedSplitType == 'equally',
                    onTap: () => setState(() => _selectedSplitType = 'equally'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _splitOption(
                    label: 'Item-wise Split',
                    icon: Icons.list_alt_rounded,
                    description: 'Pay for what you order',
                    isSelected: _selectedSplitType == 'item-wise',
                    onTap: () => setState(() => _selectedSplitType = 'item-wise'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isCreating ? null : _createGroup,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isCreating
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(color: Colors.white),
                )
                    : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.group_add_rounded),
                    SizedBox(width: 8),
                    Text('Create Group & Invite Friends', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canteenOption({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? _primary.withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? _primary : Colors.grey.shade500),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? _primary : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _splitOption({
    required String label,
    required IconData icon,
    required String description,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? _primary.withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? _primary : Colors.grey.shade500),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? _primary : Colors.grey.shade700,
              ),
            ),
            Text(
              description,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Join Group Page
// ============================================================
class JoinDiningGroupPage extends StatefulWidget {
  const JoinDiningGroupPage({super.key});

  @override
  State<JoinDiningGroupPage> createState() => _JoinDiningGroupPageState();
}

class _JoinDiningGroupPageState extends State<JoinDiningGroupPage> {
  final TextEditingController _codeController = TextEditingController();
  bool _isJoining = false;
  final Color _primary = const Color(0xFFFF6B35);

  Future<void> _joinGroup() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid 6-digit group code')),
      );
      return;
    }

    setState(() => _isJoining = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to join a group')),
        );
        return;
      }

      final groups = await FirebaseFirestore.instance
          .collection('dining_groups')
          .where('groupCode', isEqualTo: code)
          .where('status', isEqualTo: 'active')
          .limit(1)
          .get();

      if (groups.docs.isEmpty) {
        throw Exception('Invalid or expired group code');
      }

      final groupDoc = groups.docs.first;
      final groupData = groupDoc.data();
      final members = Map<String, dynamic>.from(groupData['members'] ?? {});

      if (members.containsKey(user.uid)) {
        throw Exception('You are already in this group');
      }

      members[user.uid] = {
        'name': user.displayName ?? user.email?.split('@')[0] ?? 'User',
        'email': user.email,
        'joinedAt': Timestamp.now(),
        'items': [],
        'amount': 0,
      };

      await groupDoc.reference.update({'members': members});

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DiningGroupDetailPage(
              groupId: groupDoc.id,
              groupCode: code,
              isCreator: false,
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isJoining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: const Text('Join Dining Group'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.qr_code_scanner, color: Colors.green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Enter Group Code',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Ask your friend to share the 6-digit group code',
                          style: TextStyle(fontSize: 12, color: Colors.green.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            TextFormField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 24, letterSpacing: 4, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: 'XXXXXX',
                hintStyle: TextStyle(fontSize: 24, letterSpacing: 4, color: Colors.grey.shade300),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFFF6B35), width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 20),
              ),
              onChanged: (value) {
                if (value.length == 6) _joinGroup();
              },
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isJoining ? null : _joinGroup,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isJoining
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white))
                    : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.group_add_rounded),
                    SizedBox(width: 8),
                    Text('Join Group', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Payment Details Dialog
// ============================================================
class PaymentDetailsDialog extends StatefulWidget {
  final String paymentMethod;
  final double totalAmount;
  final double perPersonAmount;
  final int memberCount;

  const PaymentDetailsDialog({
    super.key,
    required this.paymentMethod,
    required this.totalAmount,
    required this.perPersonAmount,
    required this.memberCount,
  });

  @override
  State<PaymentDetailsDialog> createState() => _PaymentDetailsDialogState();
}

class _PaymentDetailsDialogState extends State<PaymentDetailsDialog> {
  final _upiController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _cardNameController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _upiController.dispose();
    _cardNumberController.dispose();
    _cardNameController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.paymentMethod} Payment'),
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Amount:'),
                        Text(
                          '₹${widget.totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    if (widget.memberCount > 1) ...[
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Per Person (${widget.memberCount} members):'),
                          Text(
                            '₹${widget.perPersonAmount.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (widget.paymentMethod == 'UPI') ...[
                const Text('Enter UPI ID', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _upiController,
                  decoration: InputDecoration(
                    hintText: 'username@upi',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.account_balance_wallet_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Supported: Google Pay, PhonePe, Paytm, BHIM',
                    style: TextStyle(fontSize: 10, color: Colors.grey)),
              ],

              if (widget.paymentMethod == 'Card') ...[
                const Text('Card Details', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _cardNumberController,
                  decoration: InputDecoration(
                    hintText: '1234 5678 9012 3456',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.credit_card_rounded),
                  ),
                  keyboardType: TextInputType.number,
                  maxLength: 19,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _cardNameController,
                  decoration: InputDecoration(
                    hintText: 'Cardholder Name',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.person_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _expiryController,
                        decoration: InputDecoration(
                          hintText: 'MM/YY',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                        ),
                        maxLength: 5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _cvvController,
                        decoration: InputDecoration(
                          hintText: 'CVV',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.lock_rounded, size: 18),
                        ),
                        obscureText: true,
                        maxLength: 3,
                      ),
                    ),
                  ],
                ),
              ],

              if (widget.paymentMethod == 'COD') ...[
                const Center(
                  child: Icon(Icons.money_rounded, size: 50, color: Colors.orange),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pay with cash when you pick up your order',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 8),
                const Text(
                  '• Keep exact change ready at the counter\n• Show your Order ID when picking up',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isProcessing
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white))
                      : Text('Pay ₹${widget.totalAmount.toStringAsFixed(2)}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Dining Group Detail Page - COMPLETE FIXED VERSION (No Overflow)
// ============================================================
class DiningGroupDetailPage extends StatefulWidget {
  final String groupId;
  final String groupCode;
  final bool isCreator;

  const DiningGroupDetailPage({
    super.key,
    required this.groupId,
    required this.groupCode,
    required this.isCreator,
  });

  @override
  State<DiningGroupDetailPage> createState() => _DiningGroupDetailPageState();
}

class _DiningGroupDetailPageState extends State<DiningGroupDetailPage> {
  final Color _primary = const Color(0xFFFF6B35);
  String _selectedPaymentMethod = 'UPI';

  // Helper method to build payment option tiles
  Widget _buildPaymentOption({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String value,
    required String selectedValue,
    required ValueChanged<String?> onChanged,
  }) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Radio<String>(
        value: value,
        groupValue: selectedValue,
        onChanged: onChanged,
      ),
      onTap: () => onChanged(value),
    );
  }

  Future<void> _shareGroupCode() async {
    await Share.share(
      'Join my dining group on Canteen Order System!\n\n'
          'Group Code: ${widget.groupCode}\n'
          'Use this code to join and order together!',
    );
  }

  void _addItemsToGroup() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Choose Canteen to Order From',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.computer_rounded, color: Color(0xFFFF6B35)),
              ),
              title: const Text('CSE Canteen'),
              subtitle: const Text('Main canteen food items'),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CseFoodListPage(
                      groupOrderId: widget.groupId,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_cafe_rounded, color: Color(0xFFFF6B35)),
              ),
              title: const Text('Cafe'),
              subtitle: const Text('Snacks, juices & drinks'),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CafeFoodListPage(
                      groupOrderId: widget.groupId,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _proceedToPayment(double totalAmount, List cartItems, String splitType, Map members) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to continue')),
      );
      return;
    }

    final perPersonAmount = splitType == 'equally' && members.isNotEmpty
        ? totalAmount / members.length
        : 0.0;

    final paymentMethod = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String tempSelected = _selectedPaymentMethod;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Select Payment Method'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildPaymentOption(
                    icon: Icons.account_balance_wallet_rounded,
                    color: Colors.deepPurple,
                    title: 'UPI',
                    subtitle: 'Google Pay, PhonePe, Paytm',
                    value: 'UPI',
                    selectedValue: tempSelected,
                    onChanged: (value) => setDialogState(() => tempSelected = value!),
                  ),
                  _buildPaymentOption(
                    icon: Icons.credit_card_rounded,
                    color: Colors.blue,
                    title: 'Card',
                    subtitle: 'Credit/Debit Card',
                    value: 'Card',
                    selectedValue: tempSelected,
                    onChanged: (value) => setDialogState(() => tempSelected = value!),
                  ),
                  _buildPaymentOption(
                    icon: Icons.money_rounded,
                    color: Colors.orange,
                    title: 'Cash on Delivery',
                    subtitle: 'Pay at canteen counter',
                    value: 'COD',
                    selectedValue: tempSelected,
                    onChanged: (value) => setDialogState(() => tempSelected = value!),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, null),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, tempSelected),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );

    if (paymentMethod == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => PaymentDetailsDialog(
        paymentMethod: paymentMethod,
        totalAmount: totalAmount,
        perPersonAmount: perPersonAmount,
        memberCount: members.length,
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _selectedPaymentMethod = paymentMethod;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
      ),
    );

    try {
      for (var item in cartItems) {
        await FirebaseFirestore.instance.collection('cart').add({
          'name': item['name'],
          'description': item['description'] ?? '',
          'price': item['price'],
          'image': item['image'] ?? '',
          'availableTime': item['availableTime'] ?? 'All Time Available',
          'canteenType': 'cse',
          'quantity': item['quantity'],
          'orderId': null,
          'paymentMethod': paymentMethod,
          'userId': user.uid,
          'userEmail': user.email,
          'createdAt': Timestamp.now(),
          'isGroupOrder': true,
          'groupId': widget.groupId,
        });
      }

      await FirebaseFirestore.instance
          .collection('dining_groups')
          .doc(widget.groupId)
          .update({
        'status': 'completed',
        'isPaid': true,
        'paidAt': Timestamp.now(),
        'paidBy': user.uid,
        'paymentMethod': paymentMethod,
      });

      if (mounted) Navigator.pop(context);

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Payment Successful!'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${cartItems.length} items added to your cart'),
                const SizedBox(height: 8),
                Text('Total: ₹${totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Proceed to checkout to complete payment.',
                    style: TextStyle(fontSize: 12)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: const Text('Later'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AddCartPage()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Go to Cart'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: const Text('Dining Group'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: _shareGroupCode,
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('dining_groups')
            .doc(widget.groupId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) {
            return const Center(child: Text('Group not found'));
          }

          final members = Map<String, dynamic>.from(data['members'] ?? {});
          final splitType = data['splitType'] ?? 'equally';
          final totalAmount = (data['totalAmount'] ?? 0).toDouble();
          final cartItems = List.from(data['cartItems'] ?? []);
          final hasItems = cartItems.isNotEmpty;
          final isPaid = data['isPaid'] ?? false;
          final currentUserId = FirebaseAuth.instance.currentUser?.uid;

          final perPersonAmount = hasItems && splitType == 'equally' && members.isNotEmpty
              ? totalAmount / members.length
              : 0.0;

          return SingleChildScrollView(
            child: Column(
              children: [
                // Group Info Header
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: QrImageView(
                          data: widget.groupCode,
                          size: 80,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Group Code: ${widget.groupCode}',
                        style: TextStyle(fontWeight: FontWeight.bold, color: _primary, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${members.length} members • ${splitType == 'equally' ? 'Split equally' : 'Item-wise split'}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      if (isPaid)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Text('✓ Paid', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.green)),
                        ),
                      if (hasItems && splitType == 'equally' && !isPaid)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Each pays: ₹${perPersonAmount.toStringAsFixed(2)}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.green),
                          ),
                        ),
                    ],
                  ),
                ),

                // Member avatars - COMPLETELY REDESIGNED TO AVOID OVERFLOW
                SizedBox(
                  height: 80,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: members.length,
                    itemBuilder: (context, index) {
                      final entry = members.entries.elementAt(index);
                      final member = entry.value;
                      final isCurrentUser = entry.key == currentUserId;
                      return Container(
                        width: 65,
                        margin: const EdgeInsets.only(right: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: isCurrentUser ? _primary : Colors.grey.shade300,
                              child: Text(
                                member['name'][0].toUpperCase(),
                                style: TextStyle(
                                  color: isCurrentUser ? Colors.white : Colors.grey.shade700,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Flexible(
                              child: Text(
                                member['name'].length > 8
                                    ? '${member['name'].substring(0, 6)}..'
                                    : member['name'],
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: isCurrentUser ? FontWeight.bold : FontWeight.normal,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                const Divider(),

                // Group Cart Items
                if (hasItems)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.shopping_cart_rounded, color: Color(0xFFFF6B35)),
                            const SizedBox(width: 8),
                            const Text('Group Order (Shared Cart)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const Spacer(),
                            Text('${cartItems.length} items', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: cartItems.length,
                          itemBuilder: (context, index) {
                            final item = cartItems[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: _primary.withOpacity(0.1),
                                  child: Text('${index + 1}', style: TextStyle(color: _primary, fontWeight: FontWeight.bold)),
                                ),
                                title: Text(item['name'] ?? 'Unknown'),
                                subtitle: Text('Added by: ${item['addedBy'] ?? 'Unknown'}'),
                                trailing: Text(
                                  '₹${((item['price'] ?? 0) * (item['quantity'] ?? 1)).toStringAsFixed(2)}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFF6B35)),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text('No items in group order yet'),
                          SizedBox(height: 8),
                          Text('Tap "Add Items" to start ordering', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 16),

                // Bottom Buttons
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -2))],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.add_shopping_cart_rounded),
                          label: const Text('Add Items'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: isPaid ? null : _addItemsToGroup,
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (widget.isCreator && hasItems && !isPaid)
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.payment_rounded),
                            label: Text('Pay ₹${totalAmount.toStringAsFixed(2)}'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () => _proceedToPayment(totalAmount, cartItems, splitType, members),
                          ),
                        ),
                      if (widget.isCreator && hasItems && isPaid)
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.check_circle_rounded),
                            label: const Text('Paid'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: null,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}