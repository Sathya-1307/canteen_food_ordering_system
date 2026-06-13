import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'add_cart.dart';
import 'food_detail_page.dart';

class CafeFoodListPage extends StatefulWidget {
  final String? orderId;
  final String? existingPaymentMethod;
  final String? groupOrderId;  // ✅ ADD THIS - for group dining

  const CafeFoodListPage({
    super.key,
    this.orderId,
    this.existingPaymentMethod,
    this.groupOrderId,  // ✅ ADD THIS
  });

  @override
  State<CafeFoodListPage> createState() => _CafeFoodListPageState();
}

class _CafeFoodListPageState extends State<CafeFoodListPage> {
  final Map<String, int> quantities = {};

  // ── Filter state ───────────────────────────────────────────────────────────
  String _selectedFoodType = "All";
  String _selectedCategory = "All";
  String _selectedTime     = "All";

  // ── Collapsible filter panel ───────────────────────────────────────────────
  bool _filtersExpanded = false;

  // ── Search & AI state ──────────────────────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery    = "";
  bool _isAiSearching    = false;
  List<String>? _aiMatchedNames;

  String? _aiSuggestionText;
  bool _aiSuggestionLoading = false;

  // ── ANTHROPIC CONFIG — replace with your real key ─────────────────────────
  static const String _anthropicApiKey = "YOUR_ANTHROPIC_API_KEY";
  static const String _anthropicModel  = "claude-sonnet-4-20250514";
  static const String _anthropicUrl    = "https://api.anthropic.com/v1/messages";

  // ── Filter lists ───────────────────────────────────────────────────────────
  final List<String> foodTypeFilters = ["All", "Veg", "Non-Veg"];
  final List<String> categoryFilters = [
    "All", "Food", "Snacks", "Juices", "Snacks & Juices"
  ];
  final List<String> timeFilters = [
    "All",
    "All Time Available",
    "Morning",
    "Morning Break",
    "Afternoon",
    "Evening Break",
  ];

  @override
  void initState() {
    super.initState();
    if (_anthropicApiKey != "YOUR_ANTHROPIC_API_KEY") {
      _loadAiTimeSuggestion();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── AI: time-based suggestion ──────────────────────────────────────────────
  String _currentMealPeriod() {
    final h = DateTime.now().hour;
    if (h >= 6  && h < 10) return "Morning (6-10 AM)";
    if (h >= 10 && h < 11) return "Morning Break (10-11 AM)";
    if (h >= 11 && h < 14) return "Afternoon / Lunch (11 AM-2 PM)";
    if (h >= 14 && h < 17) return "Afternoon (2-5 PM)";
    if (h >= 17 && h < 19) return "Evening Break (5-7 PM)";
    return "Late evening / Night";
  }

  Future<void> _loadAiTimeSuggestion() async {
    if (_anthropicApiKey == "YOUR_ANTHROPIC_API_KEY") return;
    if (mounted) setState(() => _aiSuggestionLoading = true);
    try {
      final resp = await http.post(
        Uri.parse(_anthropicUrl),
        headers: {
          "Content-Type": "application/json",
          "x-api-key": _anthropicApiKey,
          "anthropic-version": "2023-06-01",
        },
        body: jsonEncode({
          "model": _anthropicModel,
          "max_tokens": 100,
          "messages": [
            {
              "role": "user",
              "content":
              "You are a canteen food assistant for a college cafe. "
                  "Current time period: ${_currentMealPeriod()}. "
                  "Give a single friendly 1-sentence suggestion (max 18 words) "
                  "for what students should eat right now. "
                  "No lists, no emojis, just a warm short tip.",
            }
          ],
        }),
      ).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        final body = jsonDecode(resp.body);
        final text = (body['content'] as List)
            .firstWhere((c) => c['type'] == 'text',
            orElse: () => {'text': ''})['text'] as String;
        if (mounted) setState(() => _aiSuggestionText = text.trim());
      }
    } catch (_) {}
    if (mounted) setState(() => _aiSuggestionLoading = false);
  }

  // ── AI: smart search ───────────────────────────────────────────────────────
  Future<void> _runAiSearch(
      String query, List<QueryDocumentSnapshot> allDocs) async {
    if (query.trim().isEmpty) {
      setState(() => _aiMatchedNames = null);
      return;
    }
    if (_anthropicApiKey == "YOUR_ANTHROPIC_API_KEY") {
      setState(() => _aiMatchedNames = null);
      return;
    }
    setState(() => _isAiSearching = true);

    final catalogue = allDocs.map((doc) {
      final d = doc.data() as Map<String, dynamic>;
      return {
        "name": d['name'] ?? '',
        "description": d['description'] ?? '',
        "category": d['category'] ?? '',
        "foodType": d['foodType'] ?? '',
        "availableTime": d['availableTime'] ?? '',
      };
    }).toList();

    try {
      final resp = await http.post(
        Uri.parse(_anthropicUrl),
        headers: {
          "Content-Type": "application/json",
          "x-api-key": _anthropicApiKey,
          "anthropic-version": "2023-06-01",
        },
        body: jsonEncode({
          "model": _anthropicModel,
          "max_tokens": 300,
          "messages": [
            {
              "role": "user",
              "content":
              "You are a smart canteen search assistant. "
                  "Given the food catalogue below and a user search query, "
                  "return ONLY a JSON array of food names (strings) that best match the query. "
                  "Return an empty array [] if nothing matches. "
                  "No explanation, no markdown, just raw JSON array.\n\n"
                  "Catalogue:\n${jsonEncode(catalogue)}\n\n"
                  "Query: $query",
            }
          ],
        }),
      ).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final body = jsonDecode(resp.body);
        final raw = (body['content'] as List)
            .firstWhere((c) => c['type'] == 'text',
            orElse: () => {'text': '[]'})['text'] as String;
        final cleaned = raw.replaceAll(RegExp(r'```json|```'), '').trim();
        final List<dynamic> names = jsonDecode(cleaned);
        if (mounted) setState(() => _aiMatchedNames = names.cast<String>());
      }
    } catch (_) {
      if (mounted) setState(() => _aiMatchedNames = null);
    }
    if (mounted) setState(() => _isAiSearching = false);
  }

  // ── Filter helpers ─────────────────────────────────────────────────────────
  bool get _hasActiveFilters =>
      _selectedFoodType != "All" ||
          _selectedCategory != "All" ||
          _selectedTime     != "All";

  List<QueryDocumentSnapshot> _applyFilters(
      List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data          = doc.data() as Map<String, dynamic>;
      final foodType      = data['foodType']      ?? 'Veg';
      final category      = data['category']      ?? 'Food';
      final availableTime = data['availableTime'] ?? '';
      final matchesFoodType =
          _selectedFoodType == "All" || foodType == _selectedFoodType;
      final matchesCategory =
          _selectedCategory == "All" || category == _selectedCategory;
      final matchesTime   = _selectedTime == "All" ||
          availableTime == "All Time Available" ||
          availableTime == _selectedTime;
      return matchesFoodType && matchesCategory && matchesTime;
    }).toList();
  }

  List<QueryDocumentSnapshot> _applySearch(
      List<QueryDocumentSnapshot> docs) {
    final q = _searchQuery.toLowerCase().trim();
    if (q.isEmpty) return docs;

    if (_aiMatchedNames != null) {
      final nameSet = _aiMatchedNames!.map((n) => n.toLowerCase()).toSet();
      return docs.where((doc) {
        final d = doc.data() as Map<String, dynamic>;
        return nameSet.contains((d['name'] ?? '').toLowerCase());
      }).toList();
    }

    return docs.where((doc) {
      final d    = doc.data() as Map<String, dynamic>;
      final name = (d['name']        ?? '').toLowerCase();
      final desc = (d['description'] ?? '').toLowerCase();
      final cat  = (d['category']    ?? '').toLowerCase();
      final type = (d['foodType']    ?? '').toLowerCase();
      return name.contains(q) || desc.contains(q) ||
          cat.contains(q)  || type.contains(q);
    }).toList();
  }

  void _clearFilters() => setState(() {
    _selectedFoodType = "All";
    _selectedCategory = "All";
    _selectedTime     = "All";
  });

  // ── Profile menu ───────────────────────────────────────────────────────────
  void _showProfileMenu(BuildContext context) {
    final user    = FirebaseAuth.instance.currentUser;
    final String initials =
    (user?.email ?? 'G').substring(0, 1).toUpperCase();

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
            const SizedBox(height: 24),
            Container(
              width: 72, height: 72,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFF6B35),
              ),
              child: Center(
                child: Text(initials,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 12),
            Text(user?.email ?? "No Email",
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Text("Active student",
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w500)),
            ),
            const SizedBox(height: 24),
            Divider(color: Colors.grey.shade100),
            const SizedBox(height: 8),
            ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              tileColor: Colors.red.shade50,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.logout_rounded,
                    color: Colors.red.shade600, size: 20),
              ),
              title: Text("Logout",
                  style: TextStyle(
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600)),
              trailing: Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: Colors.red.shade400),
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                Navigator.pushReplacementNamed(context, '/login');
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Add to cart ────────────────────────────────────────────────────────────
  // ✅ UPDATED: addToCart now supports Group Order
  Future<void> addToCart(Map<String, dynamic> data, int quantity) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // ✅ NEW: Handle Group Order
    if (widget.groupOrderId != null) {
      final groupRef = FirebaseFirestore.instance
          .collection('dining_groups')
          .doc(widget.groupOrderId);

      final groupDoc = await groupRef.get();
      if (groupDoc.exists) {
        final cartItems = List.from(groupDoc.data()?['cartItems'] ?? []);

        // Check if item already exists in group cart
        bool itemExists = false;
        for (var item in cartItems) {
          if (item['name'] == data['name']) {
            item['quantity'] = (item['quantity'] ?? 1) + quantity;
            itemExists = true;
            break;
          }
        }

        if (!itemExists) {
          cartItems.add({
            'name': data['name'],
            'price': data['price'],
            'quantity': quantity,
            'addedBy': user.displayName ?? user.email?.split('@')[0],
            'addedByUid': user.uid,
            'timestamp': Timestamp.now(),
          });
        }

        // Calculate new total
        final totalAmount = cartItems.fold<double>(0, (sum, item) =>
        sum + ((item['price'] as num).toDouble() * (item['quantity'] ?? 1)));

        await groupRef.update({
          'cartItems': cartItems,
          'totalAmount': totalAmount,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Added to group order!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 1),
            ),
          );
          // Navigate back to group page
          Navigator.pop(context);
        }
        return;
      }
    }

    // ✅ Existing: Regular Order with existing orderId
    final orderId = widget.orderId;

    if (orderId != null) {
      final existing = await FirebaseFirestore.instance
          .collection('cart')
          .where('userId', isEqualTo: user.uid)
          .where('orderId', isEqualTo: orderId)
          .where('name', isEqualTo: data['name'])
          .get();

      if (existing.docs.isNotEmpty) {
        final doc = existing.docs.first;
        int oldQty = doc['quantity'] ?? 1;
        await FirebaseFirestore.instance
            .collection('cart')
            .doc(doc.id)
            .update({'quantity': oldQty + quantity});
        return;
      }
    }

    // ✅ Regular Cart
    await FirebaseFirestore.instance.collection('cart').add({
      'name':          data['name'],
      'description':   data['description'],
      'price':         data['price'],
      'image':         data['image'],
      'availableTime': data['availableTime'],
      'canteenType':   'cafe',
      'quantity':      quantity,
      'orderId':       orderId,
      'paymentMethod': widget.existingPaymentMethod,
      'userId':        user.uid,
      'userEmail':     user.email,
      'createdAt':     Timestamp.now(),
    });
  }

  // ── Filter section widget ──────────────────────────────────────────────────
  Widget _buildFilterSection({
    required String label,
    required List<String> options,
    required String selected,
    required Color activeColor,
    required void Function(String) onSelected,
    String? specialOption,
    Map<String, Color>? optionColors,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 10, bottom: 4),
          child: Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade500,
                  letterSpacing: 0.8)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: options.map((option) {
              final isSelected = selected == option;
              final isSpecial  = option == specialOption;
              final chipColor  =
              isSpecial ? const Color(0xFFE07B1A) : activeColor;
              final dotColor   = optionColors?[option];

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => onSelected(option),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? chipColor.withOpacity(0.12)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isSelected ? chipColor : Colors.grey.shade200,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSpecial)
                          Padding(
                            padding: const EdgeInsets.only(right: 5),
                            child: Icon(Icons.access_time_filled_rounded,
                                size: 12, color: const Color(0xFFE07B1A)),
                          )
                        else if (dotColor != null && option != "All")
                          Padding(
                            padding: const EdgeInsets.only(right: 5),
                            child: Container(
                              width: 8, height: 8,
                              decoration: BoxDecoration(
                                  color: dotColor, shape: BoxShape.circle),
                            ),
                          ),
                        Text(
                          option,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? chipColor
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ── AI suggestion banner ───────────────────────────────────────────────────
  Widget _buildAiSuggestionBanner() {
    if (_anthropicApiKey == "YOUR_ANTHROPIC_API_KEY") return const SizedBox.shrink();
    if (_aiSuggestionLoading) {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0EA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.orange.shade100),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 14, height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.orange.shade400),
            ),
            const SizedBox(width: 10),
            Text("Getting AI suggestion...",
                style: TextStyle(fontSize: 12, color: Colors.orange.shade400)),
          ],
        ),
      );
    }
    if (_aiSuggestionText == null || _aiSuggestionText!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFF6B35).withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome_rounded,
                size: 13, color: Color(0xFFFF6B35)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("AI Suggestion",
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.orange.shade700,
                        letterSpacing: 0.6)),
                const SizedBox(height: 2),
                Text(_aiSuggestionText!,
                    style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF5C3317),
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          GestureDetector(
            onTap: _loadAiTimeSuggestion,
            child: Icon(Icons.refresh_rounded,
                size: 15, color: Colors.orange.shade400),
          ),
        ],
      ),
    );
  }

  // ── Smart search bar ───────────────────────────────────────────────────────
  Widget _buildSearchBar(List<QueryDocumentSnapshot> allDocs) {
    final bool hasKey = _anthropicApiKey != "YOUR_ANTHROPIC_API_KEY";
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(Icons.search_rounded,
                      size: 18, color: Colors.grey.shade400),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: hasKey
                            ? "Search food or ask AI..."
                            : "Search food by name or type...",
                        hintStyle: TextStyle(
                            fontSize: 12.5, color: Colors.grey.shade400),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding:
                        const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onChanged: (val) {
                        setState(() {
                          _searchQuery    = val;
                          _aiMatchedNames = null;
                        });
                      },
                      onSubmitted: (val) =>
                          _runAiSearch(val.trim(), allDocs),
                      textInputAction: TextInputAction.search,
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery    = "";
                          _aiMatchedNames = null;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(Icons.close_rounded,
                            size: 16, color: Colors.grey.shade400),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (hasKey) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _isAiSearching
                  ? null
                  : () => _runAiSearch(_searchQuery.trim(), allDocs),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _isAiSearching
                      ? Colors.grey.shade200
                      : const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: _isAiSearching
                    ? SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.grey.shade500))
                    : const Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded,
                        size: 14, color: Colors.white),
                    SizedBox(width: 5),
                    Text("AI",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Collapsible filter toggle header ───────────────────────────────────────
  Widget _buildFilterToggleHeader() {
    final activeCount = [
      _selectedFoodType != "All",
      _selectedCategory != "All",
      _selectedTime     != "All",
    ].where((v) => v).length;

    return GestureDetector(
      onTap: () => setState(() => _filtersExpanded = !_filtersExpanded),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _filtersExpanded
              ? const Color(0xFFFF6B35).withOpacity(0.08)
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _filtersExpanded
                ? const Color(0xFFFF6B35).withOpacity(0.35)
                : Colors.grey.shade200,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.tune_rounded,
                size: 16,
                color: _filtersExpanded
                    ? const Color(0xFFFF6B35)
                    : Colors.grey.shade500),
            const SizedBox(width: 8),
            Text(
              "Filters",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _filtersExpanded
                    ? const Color(0xFFFF6B35)
                    : Colors.grey.shade600,
              ),
            ),
            if (activeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text("$activeCount",
                    style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
              ),
            ],
            const Spacer(),
            if (_hasActiveFilters)
              GestureDetector(
                onTap: _clearFilters,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text("Clear",
                      style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFFF6B35),
                          fontWeight: FontWeight.bold)),
                ),
              ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _filtersExpanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: _filtersExpanded
                      ? const Color(0xFFFF6B35)
                      : Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  // ── Collapsible filter body ────────────────────────────────────────────────
  Widget _buildCollapsibleFilters() {
    return AnimatedCrossFade(
      duration: const Duration(milliseconds: 250),
      crossFadeState: _filtersExpanded
          ? CrossFadeState.showFirst
          : CrossFadeState.showSecond,
      firstChild: Container(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFilterSection(
              label: "Food Type",
              options: foodTypeFilters,
              selected: _selectedFoodType,
              activeColor: const Color(0xFF2ECC71),
              onSelected: (val) => setState(() => _selectedFoodType = val),
              optionColors: {
                "Veg":     const Color(0xFF2ECC71),
                "Non-Veg": const Color(0xFFE74C3C),
                "All":     Colors.grey,
              },
            ),
            Divider(height: 1, color: Colors.grey.shade100, indent: 16, endIndent: 16),
            _buildFilterSection(
              label: "Category",
              options: categoryFilters,
              selected: _selectedCategory,
              activeColor: const Color(0xFFFF6B35),
              onSelected: (val) => setState(() => _selectedCategory = val),
            ),
            Divider(height: 1, color: Colors.grey.shade100, indent: 16, endIndent: 16),
            _buildFilterSection(
              label: "Available Time",
              options: timeFilters,
              selected: _selectedTime,
              activeColor: const Color(0xFFE07B1A),
              onSelected: (val) => setState(() => _selectedTime = val),
              specialOption: "All Time Available",
            ),
            if (_hasActiveFilters)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFFFF6B35).withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.filter_alt_rounded,
                        size: 14, color: Color(0xFFFF6B35)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        [
                          if (_selectedFoodType != "All") _selectedFoodType,
                          if (_selectedCategory != "All") _selectedCategory,
                          if (_selectedTime != "All") _selectedTime,
                        ].join("  •  "),
                        style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFFF6B35),
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
          ],
        ),
      ),
      secondChild: const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user     = FirebaseAuth.instance.currentUser;
    final String username = user?.email?.split('@')[0] ?? 'Guest';
    final String initials = username.substring(0, 1).toUpperCase();

    // Determine button text
    String buttonText = "Add to Cart";
    if (widget.groupOrderId != null) {
      buttonText = "Add to Group";
    } else if (widget.orderId != null) {
      buttonText = "Add to Order";
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      body: CustomScrollView(
        slivers: [
          // ── SliverAppBar ───────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 160,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: const Color(0xFFFF6B35),
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [
              if (widget.groupOrderId == null) // Hide cart icon for group orders
                TextButton.icon(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AddCartPage())),
                  icon: const Icon(Icons.shopping_cart_rounded,
                      color: Colors.white, size: 20),
                  label: const Text("My Cart",
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              GestureDetector(
                onTap: () => _showProfileMenu(context),
                child: Container(
                  margin: const EdgeInsets.only(right: 16, left: 4),
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.15),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.4), width: 1.5),
                  ),
                  child: Center(
                    child: Text(initials,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14)),
                  ),
                ),
              ),
            ],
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
                      padding: const EdgeInsets.fromLTRB(20, 80, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text("Cafe Canteen",
                              style: TextStyle(
                                  fontSize: 24,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3)),
                          const SizedBox(height: 6),
                          if (widget.groupOrderId != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.purple.shade700,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.group_rounded,
                                      size: 12, color: Colors.white),
                                  const SizedBox(width: 5),
                                  Text(
                                    "Adding to Group Order",
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            )
                          else if (widget.orderId != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade700,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.edit_rounded,
                                      size: 12, color: Colors.white),
                                  const SizedBox(width: 5),
                                  Text(
                                    "Editing Order: ${widget.orderId}",
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            )
                          else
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
                                  Icon(Icons.local_cafe_rounded,
                                      size: 12,
                                      color: Colors.white.withOpacity(0.9)),
                                  const SizedBox(width: 5),
                                  Text("Campus Cafe",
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

          // ── Top panel: AI banner + search + collapsible filters ────────
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('cafe_foods')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              final allDocs = snapshot.hasData
                  ? snapshot.data!.docs
                  : <QueryDocumentSnapshot>[];

              return SliverToBoxAdapter(
                child: Container(
                  color: Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildAiSuggestionBanner(),
                      _buildSearchBar(allDocs),
                      Divider(height: 1, color: Colors.grey.shade100),
                      _buildFilterToggleHeader(),
                      _buildCollapsibleFilters(),
                      Divider(height: 1, color: Colors.grey.shade100),
                    ],
                  ),
                ),
              );
            },
          ),

          // ── Food List ──────────────────────────────────────────────────
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('cafe_foods')
                .orderBy('createdAt', descending: true)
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
                return const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text("No food items found")),
                );
              }

              final afterFilters = _applyFilters(snapshot.data!.docs);
              final filtered     = _applySearch(afterFilters);

              if (filtered.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search_off_rounded,
                              size: 56, color: Colors.grey.shade300),
                          const SizedBox(height: 12),
                          Text(
                            _searchQuery.isNotEmpty
                                ? "No items match your search"
                                : "No items match your filters",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.filter_alt_off_rounded,
                                size: 16),
                            label: const Text("Clear All Filters"),
                            onPressed: () {
                              _clearFilters();
                              _searchController.clear();
                              setState(() {
                                _searchQuery    = "";
                                _aiMatchedNames = null;
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B35),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 11),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.only(bottom: 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (context, index) {
                      final food = filtered[index];
                      final data = food.data() as Map<String, dynamic>;

                      quantities.putIfAbsent(food.id, () => 1);
                      int qty = quantities[food.id]!;

                      return Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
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
                          children: [
                            InkWell(
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(20)),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FoodDetailPage(
                                      foodData: data, foodId: food.id),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: data['image'] != null &&
                                          data['image'] != ""
                                          ? Image.network(
                                        data['image'],
                                        width: 82, height: 82,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _imagePlaceholder(),
                                      )
                                          : _imagePlaceholder(),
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
                                                  style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 15,
                                                      color: Color(0xFF2D1A0E)),
                                                ),
                                              ),
                                              Icon(Icons.arrow_forward_ios_rounded,
                                                  size: 13,
                                                  color: Colors.orange.shade300),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            data['description'] ?? '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade500),
                                          ),
                                          const SizedBox(height: 5),
                                          Row(
                                            children: [
                                              Icon(Icons.access_time_rounded,
                                                  size: 11,
                                                  color: Colors.orange.shade300),
                                              const SizedBox(width: 4),
                                              Text(
                                                data['availableTime'] ?? '',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.orange.shade400,
                                                    fontWeight: FontWeight.w500),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFF6B35),
                                                  borderRadius:
                                                  BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  "₹${data['price']}",
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 13),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              if ((data['averageRating'] ?? 0.0) > 0) ...[
                                                const Icon(Icons.star_rounded,
                                                    color: Colors.amber, size: 15),
                                                const SizedBox(width: 2),
                                                Text(
                                                  (data['averageRating'] as double)
                                                      .toStringAsFixed(1),
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.grey.shade500,
                                                      fontWeight: FontWeight.w600),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Divider(height: 1, color: Colors.orange.shade50),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF0EA),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove_rounded),
                                          color: const Color(0xFFFF6B35),
                                          iconSize: 18,
                                          onPressed: () {
                                            if (qty > 1) {
                                              setState(() =>
                                              quantities[food.id] = qty - 1);
                                            }
                                          },
                                        ),
                                        Text("$qty",
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Color(0xFF2D1A0E))),
                                        IconButton(
                                          icon: const Icon(Icons.add_rounded),
                                          color: const Color(0xFFFF6B35),
                                          iconSize: 18,
                                          onPressed: () => setState(
                                                  () => quantities[food.id] = qty + 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    icon: const Icon(Icons.shopping_cart_rounded,
                                        size: 16),
                                    label: Text(
                                      buttonText,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF6B35),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 11),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12)),
                                      elevation: 0,
                                    ),
                                    onPressed: () async {
                                      await addToCart(data, qty);
                                      if (context.mounted) {
                                        String message;
                                        if (widget.groupOrderId != null) {
                                          message = "Added to group order!";
                                        } else if (widget.orderId != null) {
                                          message = "Added to existing order";
                                        } else {
                                          message = "Added $qty item(s) to cart";
                                        }
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            backgroundColor:
                                            const Color(0xFFFF6B35),
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                BorderRadius.circular(12)),
                                            content: Text(
                                              message,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    childCount: filtered.length,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 82, height: 82,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(Icons.fastfood_rounded,
          size: 35, color: Color(0xFFFF6B35)),
    );
  }
}