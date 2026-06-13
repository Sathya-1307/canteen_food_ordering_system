import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'cse_add_food_page.dart';
import 'login_page.dart';
import 'cse_dashboard.dart';
import 'historyPage.dart';
import 'cse_revenue_page.dart';
import 'admin_feedback_dashboard.dart'; // ✅ ADD THIS IMPORT

class CseAdminPage extends StatefulWidget {
  const CseAdminPage({super.key});

  @override
  State<CseAdminPage> createState() => _CseAdminPageState();
}

class _CseAdminPageState extends State<CseAdminPage>
    with SingleTickerProviderStateMixin {
  String _selectedFoodType = "All";
  String _selectedCategory = "All";
  String _selectedTime = "All";
  String _selectedAvailability = "All";
  bool _filtersExpanded = false;

  AnimationController? _animController;
  Animation<double>? _rotateAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _rotateAnim = Tween<double>(begin: 0, end: 0.5).animate(
      CurvedAnimation(parent: _animController!, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController?.dispose();
    super.dispose();
  }

  void _toggleFilters() {
    setState(() => _filtersExpanded = !_filtersExpanded);
    if (_filtersExpanded) {
      _animController?.forward();
    } else {
      _animController?.reverse();
    }
  }

  final List<String> foodTypeFilters = ["All", "Veg", "Non-Veg"];
  final List<String> categoryFilters = [
    "All",
    "Food",
    "Snacks",
    "Juices",
    "Snacks & Juices"
  ];
  final List<String> timeFilters = [
    "All",
    "All Time Available",
    "Morning",
    "Morning Break",
    "Afternoon",
    "Evening Break",
  ];
  final List<String> availabilityFilters = ["All", "Available", "Unavailable"];

  bool get _hasActiveFilters =>
      _selectedFoodType != "All" ||
          _selectedCategory != "All" ||
          _selectedTime != "All" ||
          _selectedAvailability != "All";

  int get _activeFilterCount => [
    _selectedFoodType != "All",
    _selectedCategory != "All",
    _selectedTime != "All",
    _selectedAvailability != "All",
  ].where((b) => b).length;

  List<QueryDocumentSnapshot> _applyFilters(
      List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final foodType = data['foodType'] ?? 'Veg';
      final category = data['category'] ?? 'Food';
      final availableTime = data['availableTime'] ?? '';
      final isAvailable = data['isAvailable'] ?? true;

      final matchesFoodType =
          _selectedFoodType == "All" || foodType == _selectedFoodType;
      final matchesCategory =
          _selectedCategory == "All" || category == _selectedCategory;
      final matchesTime = _selectedTime == "All" ||
          availableTime == "All Time Available" ||
          availableTime == _selectedTime;
      final matchesAvailability = _selectedAvailability == "All" ||
          (_selectedAvailability == "Available" && isAvailable == true) ||
          (_selectedAvailability == "Unavailable" && isAvailable == false);

      return matchesFoodType &&
          matchesCategory &&
          matchesTime &&
          matchesAvailability;
    }).toList();
  }

  void _clearFilters() => setState(() {
    _selectedFoodType = "All";
    _selectedCategory = "All";
    _selectedTime = "All";
    _selectedAvailability = "All";
  });

  Future<void> _toggleAvailability(String docId, bool currentValue) async {
    await FirebaseFirestore.instance
        .collection('foods')
        .doc(docId)
        .update({'isAvailable': !currentValue});
  }

  Future<void> _showToggleConfirmation(BuildContext context, String docId,
      String name, bool currentValue) async {
    final willMakeUnavailable = currentValue;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: willMakeUnavailable
                      ? Colors.red.shade50
                      : Colors.green.shade50,
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: willMakeUnavailable
                            ? Colors.red.shade100
                            : Colors.green.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        willMakeUnavailable
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        color: willMakeUnavailable
                            ? Colors.red.shade600
                            : Colors.green.shade600,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        willMakeUnavailable
                            ? 'Mark as Unavailable'
                            : 'Mark as Available',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: willMakeUnavailable
                              ? Colors.red.shade700
                              : Colors.green.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                            height: 1.5),
                        children: [
                          TextSpan(
                            text: willMakeUnavailable
                                ? 'Customers will not be able to order\n'
                                : 'Customers will be able to order\n',
                          ),
                          TextSpan(
                            text: '"$name"',
                            style: const TextStyle(
                                color: Color(0xFF1A1A2E),
                                fontWeight: FontWeight.bold),
                          ),
                          TextSpan(
                            text: willMakeUnavailable
                                ? '\nuntil you mark it available again.'
                                : '\nagain.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: OutlinedButton.styleFrom(
                              padding:
                              const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: Colors.grey.shade300),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: Text('Cancel',
                                style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: Icon(
                              willMakeUnavailable
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            label: Text(
                              willMakeUnavailable
                                  ? 'Make Unavailable'
                                  : 'Make Available',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: willMakeUnavailable
                                  ? const Color(0xFFE74C3C)
                                  : Colors.green.shade600,
                              padding:
                              const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            onPressed: () => Navigator.pop(context, true),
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
      ),
    );

    if (confirm == true) {
      await _toggleAvailability(docId, currentValue);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              Icon(
                !currentValue
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 10),
              Text(
                !currentValue
                    ? '"$name" is now Available'
                    : '"$name" is now Unavailable',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ]),
            backgroundColor:
            !currentValue ? Colors.green.shade600 : Colors.red.shade500,
            behavior: SnackBarBehavior.floating,
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(12),
          ),
        );
      }
    }
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
            decoration: const BoxDecoration(
              color: Color(0xFFFF6B35),
              borderRadius:
              BorderRadius.only(topRight: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.restaurant_menu_rounded,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(height: 14),
                const Text("CSE Canteen",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                Text("Admin Panel",
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.75),
                        fontSize: 12,
                        letterSpacing: 1.0)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _drawerItem(
            icon: Icons.dashboard_rounded,
            label: "Orders Dashboard",
            color: Colors.blue.shade700,
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const CseDashboardPage()));
            },
          ),
          _drawerItem(
            icon: Icons.add_circle_rounded,
            label: "Add Food Item",
            color: Colors.green.shade600,
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddFoodPage()));
            },
          ),
          _drawerItem(
            icon: Icons.history_rounded,
            label: "Order History",
            color: Colors.purple.shade600,
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const HistoryPage(
                          adminEmail: "csecanteen@gmail.com")));
            },
          ),
          _drawerItem(
            icon: Icons.bar_chart_rounded,
            label: "Revenue",
            color: const Color(0xFFFF6B35),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const CseRevenuePage()));
            },
          ),
          // Suggestions Drawer Item
          _drawerItem(
            icon: Icons.lightbulb_outline_rounded,
            label: "Suggestions",
            color: Colors.amber.shade700,
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SalesSuggestionPage(canteenType: 'cse'),
                ),
              );
            },
          ),
          // ✅ NEW: Feedback Analytics Drawer Item
          _drawerItem(
            icon: Icons.feedback_rounded,
            label: "Feedback Analytics",
            color: Colors.purple.shade700,
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AdminFeedbackDashboard(),
                ),
              );
            },
          ),
          const Spacer(),
          Divider(color: Colors.grey.shade100),
          _drawerItem(
            icon: Icons.logout_rounded,
            label: "Logout",
            color: Colors.red.shade500,
            onTap: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
                    (route) => false,
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(label,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600)),
        trailing: Icon(Icons.arrow_forward_ios_rounded,
            size: 13, color: Colors.grey.shade400),
        hoverColor: color.withOpacity(0.05),
      ),
    );
  }

  void _showEditDialog(
      BuildContext context, String docId, Map<String, dynamic> data) {
    final nameController = TextEditingController(text: data['name']);
    final descController =
    TextEditingController(text: data['description']);
    final priceController =
    TextEditingController(text: data['price'].toString());

    String availableTime = data['availableTime'] ?? 'Morning';
    String foodType = data['foodType'] ?? 'Veg';
    bool isSnack = data['isSnack'] ?? false;
    bool isJuice = data['isJuice'] ?? false;

    String getCategory() {
      if (isSnack && isJuice) return "Snacks & Juices";
      if (isSnack) return "Snacks";
      if (isJuice) return "Juices";
      return "Food";
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => Dialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24)),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.deepOrange.withOpacity(0.15),
                  blurRadius: 40,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF6B35),
                    borderRadius:
                    BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.edit_rounded,
                            color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Text('Edit Food Item',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _modernInput(nameController, 'Food Name',
                            Icons.fastfood_rounded),
                        const SizedBox(height: 14),
                        _modernInput(descController, 'Description',
                            Icons.description_rounded,
                            maxLines: 3),
                        const SizedBox(height: 14),
                        _modernInput(
                            priceController, 'Price (₹)',
                            Icons.currency_rupee_rounded,
                            keyboardType: TextInputType.number),
                        const SizedBox(height: 14),
                        _modernDropdown<String>(
                          value: availableTime,
                          label: 'Available Time',
                          icon: Icons.access_time_rounded,
                          items: [
                            _buildDropdownItem('All Time Available',
                                Icons.access_time_filled, Colors.blue),
                            _buildDropdownItem('Morning',
                                Icons.wb_sunny_rounded, Colors.orange),
                            _buildDropdownItem('Morning Break',
                                Icons.free_breakfast_rounded, Colors.amber),
                            _buildDropdownItem('Afternoon',
                                Icons.wb_sunny_outlined, Colors.deepOrange),
                            _buildDropdownItem('Evening Break',
                                Icons.nights_stay_rounded, Colors.indigo),
                          ],
                          onChanged: (value) =>
                              setStateDialog(() => availableTime = value!),
                        ),
                        const SizedBox(height: 14),
                        _modernDropdown<String>(
                          value: foodType,
                          label: 'Food Type',
                          icon: Icons.eco_rounded,
                          items: [
                            DropdownMenuItem(
                              value: 'Veg',
                              child: Row(children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.green.shade700,
                                          width: 1.5)),
                                ),
                                const SizedBox(width: 10),
                                const Text('Veg'),
                              ]),
                            ),
                            DropdownMenuItem(
                              value: 'Non-Veg',
                              child: Row(children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.red.shade700,
                                          width: 1.5)),
                                ),
                                const SizedBox(width: 10),
                                const Text('Non-Veg'),
                              ]),
                            ),
                          ],
                          onChanged: (value) =>
                              setStateDialog(() => foodType = value!),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: Text("Category",
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade600,
                                        letterSpacing: 0.5)),
                              ),
                              CheckboxListTile(
                                value: isSnack,
                                onChanged: (val) => setStateDialog(
                                        () => isSnack = val ?? false),
                                title: const Text("Snacks",
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500)),
                                activeColor: Colors.orange,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                controlAffinity:
                                ListTileControlAffinity.leading,
                                dense: true,
                              ),
                              Divider(
                                  height: 1,
                                  color: Colors.grey.shade200,
                                  indent: 16,
                                  endIndent: 16),
                              CheckboxListTile(
                                value: isJuice,
                                onChanged: (val) => setStateDialog(
                                        () => isJuice = val ?? false),
                                title: const Text("Juices",
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500)),
                                activeColor: Colors.green,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                controlAffinity:
                                ListTileControlAffinity.leading,
                                dense: true,
                              ),
                              Container(
                                margin: const EdgeInsets.fromLTRB(
                                    16, 4, 16, 12),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: Colors.orange.shade100),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.label_rounded,
                                        size: 12,
                                        color: Colors.orange.shade700),
                                    const SizedBox(width: 6),
                                    Text(
                                      "Saves as: ${getCategory()}",
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.orange.shade700,
                                          fontWeight: FontWeight.w600),
                                    ),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding:
                            const EdgeInsets.symmetric(vertical: 14),
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text('Cancel',
                              style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.save_rounded,
                              size: 18, color: Colors.white),
                          label: const Text('Update Item',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF6B35),
                            shadowColor: Colors.transparent,
                            padding:
                            const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () async {
                            await FirebaseFirestore.instance
                                .collection('foods')
                                .doc(docId)
                                .update({
                              'name': nameController.text.trim(),
                              'description': descController.text.trim(),
                              'price': double.parse(priceController.text),
                              'availableTime': availableTime,
                              'foodType': foodType,
                              'isSnack': isSnack,
                              'isJuice': isJuice,
                              'category': getCategory(),
                            });
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Row(children: [
                                  Icon(Icons.check_circle_rounded,
                                      color: Colors.white, size: 18),
                                  SizedBox(width: 10),
                                  Text('Food updated successfully!',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600)),
                                ]),
                                backgroundColor: Colors.green.shade600,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(12)),
                                margin: const EdgeInsets.all(12),
                              ),
                            );
                          },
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
    );
  }

  Widget _modernInput(
      TextEditingController controller, String label, IconData icon,
      {int maxLines = 1,
        TextInputType keyboardType = TextInputType.text}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
        TextStyle(color: Colors.grey.shade500, fontSize: 13),
        prefixIcon:
        Icon(icon, size: 20, color: Colors.orange.shade400),
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
          const BorderSide(color: Color(0xFFFF6B35), width: 1.5),
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  Widget _modernDropdown<T>({
    required T value,
    required String label,
    required IconData icon,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
        TextStyle(color: Colors.grey.shade500, fontSize: 13),
        prefixIcon:
        Icon(icon, size: 20, color: Colors.orange.shade400),
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
          const BorderSide(color: Color(0xFFFF6B35), width: 1.5),
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  DropdownMenuItem<String> _buildDropdownItem(
      String value, IconData icon, Color color) {
    return DropdownMenuItem<String>(
      value: value,
      child: Row(children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Text(value),
      ]),
    );
  }

  Widget _buildFilterPanel() {
    return Container(
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: _toggleFilters,
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: _filtersExpanded
                        ? Colors.orange.shade100
                        : Colors.grey.shade100,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _hasActiveFilters
                          ? Colors.orange.shade50
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 16,
                      color: _hasActiveFilters
                          ? const Color(0xFFFF6B35)
                          : Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    "Filters",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _hasActiveFilters
                          ? const Color(0xFFFF6B35)
                          : Colors.grey.shade700,
                    ),
                  ),
                  if (_hasActiveFilters) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$_activeFilterCount',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (_hasActiveFilters)
                    GestureDetector(
                      onTap: _clearFilters,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border:
                          Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.close_rounded,
                                size: 12,
                                color: Colors.orange.shade700),
                            const SizedBox(width: 4),
                            Text(
                              "Clear",
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.orange.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  if (_rotateAnim != null)
                    RotationTransition(
                      turns: _rotateAnim!,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: Colors.grey.shade500,
                      ),
                    )
                  else
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: Colors.grey.shade500,
                    ),
                ],
              ),
            ),
          ),

          if (_hasActiveFilters && !_filtersExpanded)
            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.orange.shade50,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (_selectedFoodType != "All")
                    _summaryPill(_selectedFoodType, () {
                      setState(() => _selectedFoodType = "All");
                    }),
                  if (_selectedCategory != "All")
                    _summaryPill(_selectedCategory, () {
                      setState(() => _selectedCategory = "All");
                    }),
                  if (_selectedTime != "All")
                    _summaryPill(_selectedTime, () {
                      setState(() => _selectedTime = "All");
                    }),
                  if (_selectedAvailability != "All")
                    _summaryPill(_selectedAvailability, () {
                      setState(() => _selectedAvailability = "All");
                    }),
                ],
              ),
            ),

          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            child: _filtersExpanded
                ? Container(
              color: Colors.grey.shade50,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dropdownFilterRow(
                    label: "Food Type",
                    icon: Icons.eco_rounded,
                    iconColor: const Color(0xFF2ECC71),
                    value: _selectedFoodType,
                    options: foodTypeFilters,
                    onChanged: (v) =>
                        setState(() => _selectedFoodType = v!),
                    optionIcons: {
                      "All": Icons.select_all_rounded,
                      "Veg": Icons.circle,
                      "Non-Veg": Icons.circle,
                    },
                    optionColors: {
                      "All": Colors.grey,
                      "Veg": const Color(0xFF2ECC71),
                      "Non-Veg": const Color(0xFFE74C3C),
                    },
                  ),
                  const SizedBox(height: 10),
                  _dropdownFilterRow(
                    label: "Category",
                    icon: Icons.label_rounded,
                    iconColor: const Color(0xFFFF6B35),
                    value: _selectedCategory,
                    options: categoryFilters,
                    onChanged: (v) =>
                        setState(() => _selectedCategory = v!),
                  ),
                  const SizedBox(height: 10),
                  _dropdownFilterRow(
                    label: "Available Time",
                    icon: Icons.access_time_rounded,
                    iconColor: const Color(0xFF3498DB),
                    value: _selectedTime,
                    options: timeFilters,
                    onChanged: (v) =>
                        setState(() => _selectedTime = v!),
                    optionIcons: {
                      "All": Icons.select_all_rounded,
                      "All Time Available":
                      Icons.access_time_filled_rounded,
                      "Morning": Icons.wb_sunny_rounded,
                      "Morning Break": Icons.free_breakfast_rounded,
                      "Afternoon": Icons.wb_sunny_outlined,
                      "Evening Break": Icons.nights_stay_rounded,
                    },
                    optionColors: {
                      "All": Colors.grey,
                      "All Time Available": const Color(0xFF3498DB),
                      "Morning": Colors.orange,
                      "Morning Break": Colors.amber,
                      "Afternoon": Colors.deepOrange,
                      "Evening Break": Colors.indigo,
                    },
                  ),
                  const SizedBox(height: 10),
                  _dropdownFilterRow(
                    label: "Availability",
                    icon: Icons.visibility_rounded,
                    iconColor: Colors.teal,
                    value: _selectedAvailability,
                    options: availabilityFilters,
                    onChanged: (v) =>
                        setState(() => _selectedAvailability = v!),
                    optionColors: {
                      "All": Colors.grey,
                      "Available": Colors.green,
                      "Unavailable": Colors.red,
                    },
                  ),
                ],
              ),
            )
                : const SizedBox.shrink(),
          ),

          Divider(height: 1, color: Colors.grey.shade200),
        ],
      ),
    );
  }

  Widget _summaryPill(String label, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.orange.shade800,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close_rounded,
                size: 13, color: Colors.orange.shade700),
          ),
        ],
      ),
    );
  }

  Widget _dropdownFilterRow({
    required String label,
    required IconData icon,
    required Color iconColor,
    required String value,
    required List<String> options,
    required void Function(String?) onChanged,
    Map<String, IconData>? optionIcons,
    Map<String, Color>? optionColors,
  }) {
    final isActive = value != "All";

    return Row(
      children: [
        SizedBox(
          width: 120,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: isActive
                      ? iconColor.withOpacity(0.12)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon,
                    size: 14,
                    color: isActive ? iconColor : Colors.grey.shade400),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color:
              isActive ? iconColor.withOpacity(0.06) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isActive
                    ? iconColor.withOpacity(0.4)
                    : Colors.grey.shade200,
                width: isActive ? 1.5 : 1,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: isActive ? iconColor : Colors.grey.shade400,
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                  isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? iconColor : Colors.grey.shade700,
                ),
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(14),
                items: options.map((option) {
                  final dotColor = optionColors?[option];
                  final optIcon = optionIcons?[option];
                  return DropdownMenuItem<String>(
                    value: option,
                    child: Row(
                      children: [
                        if (optIcon != null)
                          Icon(optIcon,
                              size: 14,
                              color: dotColor ?? Colors.grey.shade400)
                        else if (dotColor != null && option != "All")
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle),
                          ),
                        const SizedBox(width: 8),
                        Text(
                          option,
                          style: TextStyle(
                            fontSize: 13,
                            color: option == value
                                ? (dotColor ?? iconColor)
                                : Colors.grey.shade700,
                            fontWeight: option == value
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      drawer: _buildDrawer(context),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: const Color(0xFFFF6B35),
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding:
              const EdgeInsets.only(left: 60, bottom: 16),
              title: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('CSE Canteen',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5)),
                  Text('Admin Panel',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 1.2)),
                ],
              ),
              background: Container(
                color: const Color(0xFFFF6B35),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -30,
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.07),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 40,
                      bottom: -20,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.07),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        body: Column(
          children: [
            _buildFilterPanel(),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('foods')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(
                              color: Color(0xFFFF6B35), strokeWidth: 3),
                          const SizedBox(height: 16),
                          Text("Loading menu...",
                              style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 14)),
                        ],
                      ),
                    );
                  }
                  if (!snapshot.hasData ||
                      snapshot.data!.docs.isEmpty) {
                    return _emptyState("No food items found",
                        Icons.fastfood_rounded, false);
                  }
                  final filtered = _applyFilters(snapshot.data!.docs);
                  if (filtered.isEmpty) {
                    return _emptyState("No items match your filters",
                        Icons.search_off_rounded, true);
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(
                        top: 8, bottom: 20, left: 12, right: 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final doc = filtered[index];
                      final data = doc.data() as Map<String, dynamic>;
                      final foodType = data['foodType'] ?? 'Veg';
                      final category = data['category'] ?? 'Food';
                      final availableTime =
                          data['availableTime'] ?? '';
                      final isVeg = foodType == 'Veg';
                      final isAllTime =
                          availableTime == 'All Time Available';
                      final bool isAvailable =
                          data['isAvailable'] ?? true;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: isAvailable
                              ? null
                              : Border.all(
                              color: Colors.red.shade200,
                              width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            if (!isAvailable)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color:
                                    Colors.white.withOpacity(0.5),
                                    borderRadius:
                                    BorderRadius.circular(18),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius:
                                        BorderRadius.circular(14),
                                        child: data['image'] != null
                                            ? ColorFiltered(
                                          colorFilter: isAvailable
                                              ? const ColorFilter
                                              .mode(
                                              Colors
                                                  .transparent,
                                              BlendMode
                                                  .multiply)
                                              : const ColorFilter
                                              .matrix([
                                            0.2126, 0.7152,
                                            0.0722, 0, 0,
                                            0.2126, 0.7152,
                                            0.0722, 0, 0,
                                            0.2126, 0.7152,
                                            0.0722, 0, 0,
                                            0, 0, 0, 1, 0,
                                          ]),
                                          child: Image.network(
                                            data['image'],
                                            width: 82,
                                            height: 82,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_,
                                                __,
                                                ___) =>
                                                _imagePlaceholder(
                                                    isAvailable),
                                          ),
                                        )
                                            : _imagePlaceholder(
                                            isAvailable),
                                      ),
                                      Positioned(
                                        top: 6,
                                        left: 6,
                                        child: Container(
                                          padding:
                                          const EdgeInsets.all(3),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                  color: Colors.black
                                                      .withOpacity(0.1),
                                                  blurRadius: 4)
                                            ],
                                          ),
                                          child: Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: isVeg
                                                  ? const Color(
                                                  0xFF2ECC71)
                                                  : const Color(
                                                  0xFFE74C3C),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                data['name'] ?? '',
                                                style: TextStyle(
                                                    fontWeight:
                                                    FontWeight.bold,
                                                    fontSize: 15,
                                                    color: isAvailable
                                                        ? const Color(
                                                        0xFF1A1A2E)
                                                        : Colors.grey
                                                        .shade400),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets
                                                  .symmetric(
                                                  horizontal: 8,
                                                  vertical: 3),
                                              decoration: BoxDecoration(
                                                color: isAvailable
                                                    ? Colors
                                                    .green.shade50
                                                    : Colors.red.shade50,
                                                borderRadius:
                                                BorderRadius.circular(
                                                    8),
                                                border: Border.all(
                                                  color: isAvailable
                                                      ? Colors.green
                                                      .shade200
                                                      : Colors.red
                                                      .shade200,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize:
                                                MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 6,
                                                    height: 6,
                                                    decoration:
                                                    BoxDecoration(
                                                      color: isAvailable
                                                          ? Colors.green
                                                          .shade600
                                                          : Colors.red
                                                          .shade500,
                                                      shape:
                                                      BoxShape.circle,
                                                    ),
                                                  ),
                                                  const SizedBox(
                                                      width: 4),
                                                  Text(
                                                    isAvailable
                                                        ? 'Available'
                                                        : 'Unavailable',
                                                    style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                        FontWeight
                                                            .bold,
                                                        color: isAvailable
                                                            ? Colors.green
                                                            .shade700
                                                            : Colors.red
                                                            .shade600),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          data['description'] ?? '',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color:
                                              Colors.grey.shade500,
                                              height: 1.4),
                                          maxLines: 2,
                                          overflow:
                                          TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            _modernChip(
                                                "₹${data['price']}",
                                                const Color(0xFF1ABC9C),
                                                Icons
                                                    .currency_rupee_rounded),
                                            _modernChip(
                                              availableTime,
                                              isAllTime
                                                  ? const Color(
                                                  0xFF3498DB)
                                                  : const Color(
                                                  0xFF9B59B6),
                                              isAllTime
                                                  ? Icons
                                                  .access_time_filled
                                                  : Icons.schedule_rounded,
                                              bold: isAllTime,
                                            ),
                                            _modernChip(
                                              category,
                                              category == 'Snacks'
                                                  ? const Color(
                                                  0xFFF39C12)
                                                  : category == 'Juices'
                                                  ? const Color(
                                                  0xFF27AE60)
                                                  : category ==
                                                  'Snacks & Juices'
                                                  ? const Color(
                                                  0xFF8E44AD)
                                                  : const Color(
                                                  0xFF2C3E50),
                                              Icons.label_rounded,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    children: [
                                      _actionButton(
                                        icon: Icons.edit_rounded,
                                        color: const Color(0xFFFF6B35),
                                        onTap: () => _showEditDialog(
                                            context, doc.id, data),
                                      ),
                                      const SizedBox(height: 8),
                                      GestureDetector(
                                        onTap: () =>
                                            _showToggleConfirmation(
                                                context,
                                                doc.id,
                                                data['name'] ?? '',
                                                isAvailable),
                                        child: Container(
                                          padding:
                                          const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: isAvailable
                                                ? Colors.green.shade50
                                                : Colors.red.shade50,
                                            borderRadius:
                                            BorderRadius.circular(
                                                10),
                                            border: Border.all(
                                              color: isAvailable
                                                  ? Colors
                                                  .green.shade200
                                                  : Colors.red.shade200,
                                            ),
                                          ),
                                          child: Icon(
                                            isAvailable
                                                ? Icons.visibility_rounded
                                                : Icons
                                                .visibility_off_rounded,
                                            color: isAvailable
                                                ? Colors.green.shade600
                                                : Colors.red.shade500,
                                            size: 18,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
      {required IconData icon,
        required Color color,
        required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _modernChip(String label, Color color, IconData icon,
      {bool bold = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight:
                  bold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _imagePlaceholder([bool isAvailable = true]) {
    return Container(
      width: 82,
      height: 82,
      decoration: BoxDecoration(
        color: isAvailable
            ? Colors.orange.shade50
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(Icons.restaurant_rounded,
          color: isAvailable
              ? Colors.orange.shade200
              : Colors.grey.shade300,
          size: 32),
    );
  }

  Widget _emptyState(String msg, IconData icon, bool showClear) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
                color: Colors.orange.shade50, shape: BoxShape.circle),
            child:
            Icon(icon, size: 52, color: Colors.orange.shade200),
          ),
          const SizedBox(height: 20),
          Text(msg,
              style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF1A1A2E),
                  fontWeight: FontWeight.w600)),
          if (showClear) ...[
            const SizedBox(height: 8),
            Text("Try adjusting your filters",
                style: TextStyle(
                    fontSize: 13, color: Colors.grey.shade400)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
              label: const Text('Clear All Filters'),
              onPressed: _clearFilters,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// SALES SUGGESTION PAGE
// ============================================================
class SalesSuggestionPage extends StatefulWidget {
  final String? canteenType;
  const SalesSuggestionPage({super.key, this.canteenType});

  @override
  State<SalesSuggestionPage> createState() => _SalesSuggestionPageState();
}

class _SalesSuggestionPageState extends State<SalesSuggestionPage> {
  Map<String, Map<String, int>> _weeklySalesData = {};
  bool _isLoading = true;
  String? _error;

  final List<String> _weekdays = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  final Map<String, String> _dayIcons = {
    'Sunday': '☀️',
    'Monday': '🌙',
    'Tuesday': '⚡',
    'Wednesday': '💧',
    'Thursday': '🌳',
    'Friday': '💖',
    'Saturday': '🎉',
  };

  @override
  void initState() {
    super.initState();
    _fetchAndAnalyzeOrders();
  }

  Future<void> _fetchAndAnalyzeOrders() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      Query query = FirebaseFirestore.instance.collection('orders');

      if (widget.canteenType != null && widget.canteenType!.isNotEmpty) {
        final lowerCaseType = widget.canteenType!.toLowerCase();
        if (lowerCaseType == 'cse') {
          query = query.where('canteenType', whereIn: ['cse', 'CSE']);
        } else {
          query = query.where('canteenType', isEqualTo: widget.canteenType);
        }
      }

      final snapshot = await query.get();

      if (!mounted) return;

      final Map<String, Map<String, int>> salesData = {};
      for (var day in _weekdays) {
        salesData[day] = {};
      }

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;

        Timestamp? timestamp = data['createdAt'] ?? data['paymentTime'];
        if (timestamp == null) continue;

        final DateTime orderDate = timestamp.toDate();
        final String weekday = _getWeekdayName(orderDate.weekday);

        final String itemName = data['name'] ?? 'Unknown Item';
        final int quantity = data['quantity'] ?? 1;

        salesData[weekday]![itemName] =
            (salesData[weekday]![itemName] ?? 0) + quantity;
      }

      final Map<String, Map<String, int>> sortedData = {};
      for (var day in _weekdays) {
        final items = salesData[day]!;
        final sortedEntries = items.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        final topItems = <String, int>{};
        for (int i = 0; i < sortedEntries.length && i < 5; i++) {
          topItems[sortedEntries[i].key] = sortedEntries[i].value;
        }
        sortedData[day] = topItems;
      }

      setState(() {
        _weeklySalesData = sortedData;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _getWeekdayName(int weekday) {
    switch (weekday) {
      case 1: return 'Monday';
      case 2: return 'Tuesday';
      case 3: return 'Wednesday';
      case 4: return 'Thursday';
      case 5: return 'Friday';
      case 6: return 'Saturday';
      case 7: return 'Sunday';
      default: return 'Monday';
    }
  }

  bool _hasAnyData() {
    for (var day in _weekdays) {
      if (_weeklySalesData[day]!.isNotEmpty) return true;
    }
    return false;
  }

  Widget _getMedalIcon(int rank) {
    switch (rank) {
      case 0:
        return const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD700), size: 20);
      case 1:
        return const Icon(Icons.emoji_events_rounded, color: Color(0xFFC0C0C0), size: 20);
      case 2:
        return const Icon(Icons.emoji_events_rounded, color: Color(0xFFCD7F32), size: 20);
      default:
        return Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '${rank + 1}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('Sales Suggestions'),
        backgroundColor: const Color(0xFFFF6B35),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchAndAnalyzeOrders,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFFFF6B35)),
            SizedBox(height: 16),
            Text('Analyzing order data...'),
          ],
        ),
      )
          : _error != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 64, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Text('Error: $_error', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchAndAnalyzeOrders,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                foregroundColor: Colors.white,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : !_hasAnyData()
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bar_chart_rounded, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'No order data available',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            Text(
              'Orders will appear here once customers place them',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _weekdays.length,
        itemBuilder: (context, index) {
          final day = _weekdays[index];
          final items = _weeklySalesData[day]!;

          if (items.isEmpty) return const SizedBox.shrink();

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${_dayIcons[day]} ',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        day.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFFFF6B35),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${items.length} items',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: items.entries.toList().asMap().entries.map((entry) {
                      final rank = entry.key;
                      final itemEntry = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            _getMedalIcon(rank),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                itemEntry.key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.green.shade200),
                              ),
                              child: Text(
                                '${itemEntry.value} sold',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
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