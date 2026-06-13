import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

// ─────────────────────────────────────────────
// Payment Method Enum
// ─────────────────────────────────────────────
enum PaymentMethod { upi, card, cod }

// ─────────────────────────────────────────────
// Payment Bottom Sheet
// ─────────────────────────────────────────────
class PaymentBottomSheet extends StatefulWidget {
  final double totalPrice;
  const PaymentBottomSheet({super.key, required this.totalPrice});

  @override
  State<PaymentBottomSheet> createState() => _PaymentBottomSheetState();
}

class _PaymentBottomSheetState extends State<PaymentBottomSheet> {
  PaymentMethod _selected = PaymentMethod.upi;

  final _upiController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _nameController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();

  bool _processing = false;
  bool _cardObscured = true;

  static const _primary = Color(0xFFFF6B35);

  @override
  void dispose() {
    _upiController.dispose();
    _cardNumberController.dispose();
    _nameController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  String _formatCardNumber(String value) {
    value = value.replaceAll(' ', '');
    final buffer = StringBuffer();
    for (int i = 0; i < value.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(value[i]);
    }
    return buffer.toString();
  }

  bool _validate() {
    if (_selected == PaymentMethod.upi) {
      if (_upiController.text.trim().isEmpty ||
          !_upiController.text.contains('@')) {
        _showError('Enter a valid UPI ID (e.g. name@upi)');
        return false;
      }
    } else if (_selected == PaymentMethod.card) {
      final cardNum = _cardNumberController.text.replaceAll(' ', '');
      if (cardNum.length < 16) {
        _showError('Enter a valid 16-digit card number');
        return false;
      }
      if (_nameController.text.trim().isEmpty) {
        _showError('Enter cardholder name');
        return false;
      }
      if (_expiryController.text.length < 5) {
        _showError('Enter valid expiry (MM/YY)');
        return false;
      }
      if (_cvvController.text.length < 3) {
        _showError('Enter valid CVV');
        return false;
      }
    }
    return true;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _confirmPayment() async {
    if (!_validate()) return;
    if (_selected != PaymentMethod.cod) {
      setState(() => _processing = true);
      await Future.delayed(const Duration(seconds: 2));
      setState(() => _processing = false);
    }
    if (mounted) Navigator.pop(context, _selected);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _primary.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.payment_rounded,
                        color: _primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Payment',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      Text('OrderEase · Canteen',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade500)),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      '₹${widget.totalPrice.toStringAsFixed(2)}',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.green.shade700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 10),
                    child: Text('Choose Payment Method',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade500,
                            letterSpacing: 0.8)),
                  ),
                  _methodTile(
                    value: PaymentMethod.upi,
                    icon: Icons.account_balance_wallet_rounded,
                    iconColor: Colors.deepPurple,
                    bgColor: Colors.deepPurple.shade50,
                    title: 'UPI',
                    subtitle: 'GPay, PhonePe, Paytm & more',
                    badge: 'INSTANT',
                    badgeColor: Colors.deepPurple,
                  ),
                  const SizedBox(height: 8),
                  _methodTile(
                    value: PaymentMethod.card,
                    icon: Icons.credit_card_rounded,
                    iconColor: Colors.blue.shade700,
                    bgColor: Colors.blue.shade50,
                    title: 'Credit / Debit Card',
                    subtitle: 'Visa, Mastercard, RuPay',
                    badge: 'SECURE',
                    badgeColor: Colors.blue.shade700,
                  ),
                  const SizedBox(height: 8),
                  _methodTile(
                    value: PaymentMethod.cod,
                    icon: Icons.money_rounded,
                    iconColor: Colors.orange.shade700,
                    bgColor: Colors.orange.shade50,
                    title: 'Cash on Delivery',
                    subtitle: 'Pay when you pick up your order',
                    badge: 'COD',
                    badgeColor: Colors.orange.shade700,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                      begin: const Offset(0, 0.1), end: Offset.zero)
                      .animate(animation),
                  child: child,
                ),
              ),
              child: _buildDetailForm(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  onPressed: _processing ? null : _confirmPayment,
                  child: _processing
                      ? const SizedBox(
                    height: 20, width: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5),
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _selected == PaymentMethod.cod
                            ? Icons.check_circle_outline
                            : Icons.lock_rounded,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _selected == PaymentMethod.cod
                            ? 'Confirm Order'
                            : 'Pay ₹${widget.totalPrice.toStringAsFixed(2)} Securely',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_selected != PaymentMethod.cod)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.verified_user_rounded,
                        size: 14, color: Colors.grey.shade400),
                    const SizedBox(width: 5),
                    Text('100% secure payments · SSL encrypted',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade500)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _methodTile({
    required PaymentMethod value,
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required String badge,
    required Color badgeColor,
  }) {
    final selected = _selected == value;
    return GestureDetector(
      onTap: () => setState(() => _selected = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? _primary.withOpacity(0.05)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _primary : Colors.grey.shade200,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: bgColor, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey.shade500)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(badge,
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: badgeColor,
                      letterSpacing: 0.5)),
            ),
            const SizedBox(width: 10),
            Container(
              width: 20, height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? _primary : Colors.grey.shade400,
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                child: Container(
                  width: 10, height: 10,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: _primary,
                  ),
                ),
              )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailForm() {
    switch (_selected) {
      case PaymentMethod.upi:  return _upiForm();
      case PaymentMethod.card: return _cardForm();
      case PaymentMethod.cod:  return _codInfo();
    }
  }

  Widget _upiForm() {
    return Padding(
      key: const ValueKey('upi'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Enter UPI ID'),
          const SizedBox(height: 8),
          TextFormField(
            controller: _upiController,
            keyboardType: TextInputType.emailAddress,
            decoration: _inputDeco(
              hint: 'mobilenumber@upi or name@okaxis',
              prefix: Icons.account_balance_wallet_rounded,
              prefixColor: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 10),
          Text('Supported apps:',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: ['GPay', 'PhonePe', 'Paytm', 'BHIM', 'Amazon Pay']
                .map((app) => Chip(
              label: Text(app,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w500)),
              backgroundColor: _primary.withOpacity(0.07),
              side: BorderSide(color: _primary.withOpacity(0.25)),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ))
                .toList(),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _cardForm() {
    return Padding(
      key: const ValueKey('card'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Card Details'),
          const SizedBox(height: 10),
          TextFormField(
            controller: _cardNumberController,
            keyboardType: TextInputType.number,
            maxLength: 19,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              TextInputFormatter.withFunction((oldValue, newValue) {
                final text = _formatCardNumber(newValue.text);
                return newValue.copyWith(
                    text: text,
                    selection:
                    TextSelection.collapsed(offset: text.length));
              }),
            ],
            decoration: _inputDeco(
              hint: '0000 0000 0000 0000',
              label: 'Card Number',
              prefix: Icons.credit_card_rounded,
              prefixColor: Colors.blue.shade700,
              counterText: '',
              suffix: _cardObscured
                  ? null
                  : IconButton(
                  icon: const Icon(Icons.visibility_off_rounded, size: 18),
                  onPressed: () =>
                      setState(() => _cardObscured = true)),
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: _inputDeco(
              hint: 'As on card',
              label: 'Cardholder Name',
              prefix: Icons.person_outline_rounded,
              prefixColor: Colors.blue.shade700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _expiryController,
                  keyboardType: TextInputType.number,
                  maxLength: 5,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      var text = newValue.text;
                      if (text.length == 2 && !text.contains('/')) {
                        text = '$text/';
                      }
                      return newValue.copyWith(
                          text: text,
                          selection: TextSelection.collapsed(
                              offset: text.length));
                    }),
                  ],
                  decoration: _inputDeco(
                    hint: 'MM/YY',
                    label: 'Expiry',
                    prefix: Icons.calendar_month_rounded,
                    prefixColor: Colors.blue.shade700,
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _cvvController,
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  obscureText: true,
                  decoration: _inputDeco(
                    hint: '•••',
                    label: 'CVV',
                    prefix: Icons.lock_outline_rounded,
                    prefixColor: Colors.blue.shade700,
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.verified_user_rounded,
                  size: 13, color: Colors.green),
              const SizedBox(width: 4),
              Text('Visa, Mastercard, RuPay accepted',
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey.shade500)),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _codInfo() {
    return Padding(
      key: const ValueKey('cod'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0EA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    color: Colors.orange.shade700, size: 18),
                const SizedBox(width: 8),
                Text('Cash on Delivery',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade800,
                        fontSize: 14)),
              ],
            ),
            const SizedBox(height: 8),
            _codPoint('💵',
                'Pay ₹${widget.totalPrice.toStringAsFixed(2)} when you collect your order'),
            _codPoint('🕐', 'Keep exact change ready at the counter'),
            _codPoint('📦', 'Order will be prepared after placement'),
            _codPoint('✅', 'Show your Order ID when picking up'),
          ],
        ),
      ),
    );
  }

  Widget _codPoint(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 12, color: Colors.orange.shade900)),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(text,
        style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.grey.shade500,
            letterSpacing: 0.8));
  }

  InputDecoration _inputDeco({
    required String hint,
    String? label,
    required IconData prefix,
    required Color prefixColor,
    String? counterText,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      labelText: label,
      counterText: counterText,
      prefixIcon: Icon(prefix, size: 18, color: prefixColor),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFFFF8F4),
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.orange.shade100)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.orange.shade100)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primary, width: 1.5)),
    );
  }
}

// ─────────────────────────────────────────────
// Main AddCartPage
// ─────────────────────────────────────────────
class AddCartPage extends StatelessWidget {
  const AddCartPage({super.key});

  static const _primary = Color(0xFFFF6B35);

  Future<void> _updateQuantity(String docId, int newQuantity) async {
    if (newQuantity <= 0) {
      await FirebaseFirestore.instance.collection('cart').doc(docId).delete();
    } else {
      await FirebaseFirestore.instance
          .collection('cart')
          .doc(docId)
          .update({'quantity': newQuantity});
    }
  }

  Future<void> _deleteItem(BuildContext context, String docId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('Remove Item'),
          ],
        ),
        content: const Text('Remove this item from your cart?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('cart').doc(docId).delete();
    }
  }

  String generateOrderId() {
    final random = Random();
    return "ORD${random.nextInt(900000) + 100000}";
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

  Future<void> sendEmail(
      String email,
      String orderId,
      String items,
      String totalPrice,
      String paymentMethod,
      String paymentTime,
      ) async {
    const serviceId = 'service_t5e6tim';
    const templateId = 'template_ji9ndj7';
    const publicKey = '9aLDI_nlsm_9CYutU';

    final url = Uri.parse('https://api.emailjs.com/api/v1.0/email/send');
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
          'items': items,
          'total_price': totalPrice,
          'payment_method': paymentMethod,
          'payment_time': paymentTime,
        }
      }),
    );
  }

  Future<void> _initiateCheckout(
      BuildContext context,
      List<QueryDocumentSnapshot> cartItems,
      double totalPrice,
      ) async {
    // Check if this is modifying an existing order (has paymentMethod in cart)
    String? existingPaymentMethod;
    for (var doc in cartItems) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['paymentMethod'] != null && data['paymentMethod'].toString().isNotEmpty) {
        existingPaymentMethod = data['paymentMethod'];
        break;
      }
    }

    final bool isModifyingOrder = existingPaymentMethod != null;

    PaymentMethod? paymentMethod;

    if (isModifyingOrder) {
      // Convert existing payment method string to enum
      if (existingPaymentMethod == 'UPI') {
        paymentMethod = PaymentMethod.upi;
      } else if (existingPaymentMethod == 'Card') {
        paymentMethod = PaymentMethod.card;
      } else {
        paymentMethod = PaymentMethod.cod;
      }

      // FIXED: Show confirmation dialog for additional payment - No overflow
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_shopping_cart, color: Color(0xFFFF6B35)),
              SizedBox(width: 8),
              Text('Add Items to Order'),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add items to existing order?'),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.07),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(Icons.payment_rounded,
                          size: 14, color: Color(0xFFFF6B35)),
                      Flexible(
                        child: Text('Payment: $existingPaymentMethod',
                            style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFFFF6B35),
                                fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text('Additional amount: ₹${totalPrice.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add to Order'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;
    } else {
      // New order - show payment bottom sheet
      paymentMethod = await showModalBottomSheet<PaymentMethod>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => PaymentBottomSheet(totalPrice: totalPrice),
      );

      if (paymentMethod == null || !context.mounted) return;
    }

    await _checkout(context, cartItems, totalPrice, paymentMethod, existingPaymentMethod);
  }

  Future<void> _checkout(
      BuildContext context,
      List<QueryDocumentSnapshot> cartItems,
      double totalPrice,
      PaymentMethod? newPaymentMethod,
      String? existingPaymentMethod,
      ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final DateTime paymentDateTime = DateTime.now();
    final Timestamp paymentTimestamp = Timestamp.fromDate(paymentDateTime);
    final String paymentTimeReadable = _formatDateTime(paymentDateTime);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
          child: CircularProgressIndicator(color: _primary)),
    );

    final batch = FirebaseFirestore.instance.batch();

    // Get all unique orderIds from cart
    final Set<String> uniqueOrderIds = {};
    String? existingOrderId;

    for (var doc in cartItems) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['orderId'] != null && data['orderId'].toString().isNotEmpty) {
        uniqueOrderIds.add(data['orderId'].toString());
      }
    }

    // Determine if modifying existing order
    final bool isModifyingOrder = uniqueOrderIds.length == 1 && existingPaymentMethod != null;
    String orderId;

    if (isModifyingOrder) {
      orderId = uniqueOrderIds.first;
      print('✅ Modifying existing order: $orderId');
    } else {
      orderId = generateOrderId();
      print('✅ Creating new order: $orderId');
    }

    String allItems = "";

    // Determine payment method label
    final String methodLabel = existingPaymentMethod ??
        (newPaymentMethod == PaymentMethod.upi ? 'UPI' :
        newPaymentMethod == PaymentMethod.card ? 'Card' : 'Cash on Delivery');

    try {
      for (var doc in cartItems) {
        final data = doc.data() as Map<String, dynamic>;
        int quantity = data['quantity'] ?? 1;
        double price = (data['price'] ?? 0).toDouble();

        allItems +=
        "• ${data['name']} x$quantity - ₹${(price * quantity).toStringAsFixed(2)}\n";

        final orderRef =
        FirebaseFirestore.instance.collection('orders').doc();

        batch.set(orderRef, {
          'orderId': orderId,
          'name': data['name'],
          'description': data['description'],
          'price': price,
          'quantity': quantity,
          'image': data['image'],
          'availableTime': data['availableTime'],
          'canteenType': data['canteenType'],
          'status': 'Pending',
          'userId': user.uid,
          'userEmail': user.email,
          'paymentMethod': methodLabel,
          'createdAt': Timestamp.now(),
          'paymentTime': paymentTimestamp,
          'paymentTimeReadable': paymentTimeReadable,
          'isAdditionalItem': isModifyingOrder ? true : false,
          'originalOrderId': isModifyingOrder ? orderId : null,
        });

        batch.delete(doc.reference);
      }

      await batch.commit();

      await sendEmail(
        user.email!,
        orderId,
        allItems,
        totalPrice.toStringAsFixed(2),
        methodLabel,
        paymentTimeReadable,
      );

      if (context.mounted) Navigator.pop(context);

      if (context.mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green.shade50,
                  ),
                  child: const Icon(Icons.check_circle_rounded,
                      color: Colors.green, size: 52),
                ),
                const SizedBox(height: 14),
                Text(
                    isModifyingOrder ? 'Order Updated!' : 'Order Placed!',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 20)),
                const SizedBox(height: 6),
                Text('Order ID: $orderId',
                    style: TextStyle(
                        color: Colors.grey.shade500, fontSize: 13)),
                if (isModifyingOrder) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Additional items added to your existing order',
                      style: TextStyle(fontSize: 11, color: Color(0xFFFF6B35)),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8F4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade100),
                  ),
                  child: Column(
                    children: [
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          const Icon(Icons.payment_rounded,
                              size: 15, color: _primary),
                          Text(methodLabel,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
                          const SizedBox(width: 4),
                          Text(
                            '₹${totalPrice.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: _primary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          Icon(Icons.access_time_rounded,
                              size: 13, color: Colors.grey.shade400),
                          Text(paymentTimeReadable,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Confirmation email sent to your inbox.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.grey.shade400, fontSize: 12),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.pop(context);
                  },
                  child: const Text('Done',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e",
                style: const TextStyle(fontWeight: FontWeight.w600)),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
          body: Center(child: Text("User not logged in")));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: _primary,
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Container(
                color: _primary,
                child: Stack(
                  children: [
                    Positioned(
                      right: -40, top: -40,
                      child: Container(
                        width: 180, height: 180,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.06),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -20, bottom: 0,
                      child: Container(
                        width: 100, height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.06),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 70, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text("My Cart",
                              style: TextStyle(
                                  fontSize: 24,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3)),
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
                .collection('cart')
                .where('userId', isEqualTo: user.uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  child: Center(
                      child: CircularProgressIndicator(color: _primary)),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_cart_outlined,
                            size: 80, color: Colors.orange.shade200),
                        const SizedBox(height: 16),
                        Text("Your cart is empty",
                            style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w500)),
                        const SizedBox(height: 8),
                        Text("Add items from the food list",
                            style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade400)),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text("Browse Food"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final cartItems = snapshot.data!.docs;
              double totalPrice = 0;
              int totalItems = 0;
              for (var doc in cartItems) {
                final data = doc.data() as Map<String, dynamic>;
                int qty = data['quantity'] ?? 1;
                double price = (data['price'] ?? 0).toDouble();
                totalPrice += price * qty;
                totalItems += qty;
              }

              return SliverToBoxAdapter(
                child: Column(
                  children: [
                    Container(
                      color: _primary.withOpacity(0.06),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.shopping_cart_rounded,
                              size: 16, color: _primary),
                          const SizedBox(width: 6),
                          Text(
                            "$totalItems item${totalItems == 1 ? '' : 's'} in cart",
                            style: const TextStyle(
                                fontSize: 13,
                                color: _primary,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),

                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      itemCount: cartItems.length,
                      itemBuilder: (context, index) {
                        final doc = cartItems[index];
                        final data =
                        doc.data() as Map<String, dynamic>;
                        int quantity = data['quantity'] ?? 1;
                        double price =
                        (data['price'] ?? 0).toDouble();
                        double itemTotal = price * quantity;
                        final String canteenType =
                            data['canteenType'] ?? 'cse';
                        final String availableTime =
                            data['availableTime'] ?? '';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: Colors.orange.shade100),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.orange.withOpacity(0.07),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius:
                                  BorderRadius.circular(14),
                                  child: data['image'] != null &&
                                      data['image'] != ""
                                      ? Image.network(data['image'],
                                      width: 72,
                                      height: 72,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _imagePlaceholder())
                                      : _imagePlaceholder(),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                                data['name'] ?? '',
                                                style: const TextStyle(
                                                    fontWeight:
                                                    FontWeight.bold,
                                                    fontSize: 15,
                                                    color: Color(
                                                        0xFF2D1A0E))),
                                          ),
                                          GestureDetector(
                                            onTap: () => _deleteItem(
                                                context, doc.id),
                                            child: Container(
                                              padding:
                                              const EdgeInsets.all(
                                                  4),
                                              decoration: BoxDecoration(
                                                color:
                                                Colors.red.shade50,
                                                borderRadius:
                                                BorderRadius
                                                    .circular(8),
                                              ),
                                              child: Icon(
                                                  Icons.delete_outline,
                                                  color:
                                                  Colors.red.shade400,
                                                  size: 18),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 5, runSpacing: 4,
                                        children: [
                                          _chip(
                                            canteenType == 'cse'
                                                ? '🏫 CSE'
                                                : '☕ Cafe',
                                            canteenType == 'cse'
                                                ? _primary
                                                : Colors.brown.shade400,
                                          ),
                                          if (availableTime.isNotEmpty)
                                            _chip(availableTime,
                                                Colors.orange.shade400,
                                                icon: Icons
                                                    .access_time_rounded),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        mainAxisAlignment:
                                        MainAxisAlignment
                                            .spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                  "₹${price.toStringAsFixed(0)} each",
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey
                                                          .shade500)),
                                              Text(
                                                  "₹${itemTotal.toStringAsFixed(0)}",
                                                  style: const TextStyle(
                                                      fontWeight:
                                                      FontWeight.bold,
                                                      fontSize: 15,
                                                      color: _primary)),
                                            ],
                                          ),
                                          Container(
                                            decoration: BoxDecoration(
                                              color: const Color(
                                                  0xFFFFF0EA),
                                              borderRadius:
                                              BorderRadius.circular(
                                                  12),
                                            ),
                                            child: Row(
                                              mainAxisSize:
                                              MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(Icons
                                                      .remove_rounded),
                                                  color: _primary,
                                                  iconSize: 18,
                                                  onPressed: () =>
                                                      _updateQuantity(
                                                          doc.id,
                                                          quantity - 1),
                                                ),
                                                Text("$quantity",
                                                    style: const TextStyle(
                                                        fontWeight:
                                                        FontWeight
                                                            .bold,
                                                        fontSize: 14,
                                                        color: Color(
                                                            0xFF2D1A0E))),
                                                IconButton(
                                                  icon: const Icon(Icons
                                                      .add_rounded),
                                                  color: _primary,
                                                  iconSize: 18,
                                                  onPressed: () =>
                                                      _updateQuantity(
                                                          doc.id,
                                                          quantity + 1),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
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

                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(
                            top: BorderSide(
                                color: Colors.orange.shade100)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.08),
                            blurRadius: 12,
                            offset: const Offset(0, -4),
                          ),
                        ],
                      ),
                      padding:
                      const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                  "$totalItems item${totalItems == 1 ? '' : 's'}",
                                  style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 13)),
                              Text(
                                  "₹${totalPrice.toStringAsFixed(2)}",
                                  style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 13)),
                            ],
                          ),
                          Divider(
                              height: 16,
                              color: Colors.orange.shade50),
                          Row(
                            mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                            children: [
                              const Text("Total Amount",
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                              Text(
                                  "₹${totalPrice.toStringAsFixed(2)}",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                      color: _primary)),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              icon: const Icon(
                                  Icons.payment_rounded,
                                  size: 18),
                              label: Text(
                                "Proceed to Payment • ₹${totalPrice.toStringAsFixed(2)}",
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 15),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                              onPressed: () => _initiateCheckout(
                                  context, cartItems, totalPrice),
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
        ],
      ),
    );
  }

  Widget _chip(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
          ],
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 72, height: 72,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(Icons.fastfood_rounded,
          color: _primary, size: 30),
    );
  }
}