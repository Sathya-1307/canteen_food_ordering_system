import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';  // ✅ ADD THIS IMPORT

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _formKey = GlobalKey<FormState>();

  // User info
  String? _userEmail;
  String? _userName;

  // Feedback fields
  String _selectedCanteen = 'cse'; // 'cse' or 'cafe'
  double _foodQualityRating = 3;
  double _serviceSpeedRating = 3;
  double _cleanlinessRating = 3;
  double _valueForMoneyRating = 3;

  // Text feedback
  final TextEditingController _suggestionController = TextEditingController();
  final TextEditingController _favoriteDishController = TextEditingController();

  // Selected feedback questions
  String? _selectedIssue;
  bool _wouldRecommend = true;

  bool _isSubmitting = false;

  final Color _primary = const Color(0xFFFF6B35);

  // Feedback questions options
  final List<String> _issueOptions = [
    'Food Quality',
    'Service Speed',
    'Cleanliness',
    'Staff Behavior',
    'Pricing',
    'Portion Size',
    'Packaging',
    'Other'
  ];

  // Rating labels
  final Map<double, String> _ratingLabels = {
    1: 'Very Poor',
    2: 'Poor',
    3: 'Average',
    4: 'Good',
    5: 'Excellent',
  };

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  @override
  void dispose() {
    _suggestionController.dispose();
    _favoriteDishController.dispose();
    super.dispose();
  }

  Future<void> _loadUserInfo() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        _userEmail = user.email;
        _userName = user.displayName ?? user.email?.split('@')[0] ?? 'User';
      });
    }
  }

  Future<void> _submitFeedback() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not logged in');

      final feedbackData = {
        'userId': user.uid,
        'userEmail': _userEmail,
        'userName': _userName,
        'canteenType': _selectedCanteen,
        'ratings': {
          'foodQuality': _foodQualityRating,
          'serviceSpeed': _serviceSpeedRating,
          'cleanliness': _cleanlinessRating,
          'valueForMoney': _valueForMoneyRating,
        },
        'averageRating': (_foodQualityRating + _serviceSpeedRating + _cleanlinessRating + _valueForMoneyRating) / 4,
        'suggestions': _suggestionController.text.trim(),
        'favoriteDish': _favoriteDishController.text.trim(),
        'selectedIssue': _selectedIssue,
        'wouldRecommend': _wouldRecommend,
        'createdAt': Timestamp.now(),
        'status': 'Pending', // Pending, Reviewed, Resolved
      };

      await FirebaseFirestore.instance.collection('feedback').add(feedbackData);

      if (mounted) {
        _showSuccessDialog();
        _clearForm();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting feedback: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.feedback_rounded, color: Colors.green, size: 28),
            SizedBox(width: 10),
            Text('Thank You!'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Your feedback has been submitted successfully.'),
            SizedBox(height: 8),
            Text(
              'We value your opinion and will use it to improve our service.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _clearForm() {
    _suggestionController.clear();
    _favoriteDishController.clear();
    setState(() {
      _selectedIssue = null;
      _wouldRecommend = true;
      _foodQualityRating = 3;
      _serviceSpeedRating = 3;
      _cleanlinessRating = 3;
      _valueForMoneyRating = 3;
    });
  }

  Widget _buildRatingRow(String title, double value, Function(double) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(width: 8),
            Text(
              _ratingLabels[value.round()] ?? '',
              style: TextStyle(
                fontSize: 12,
                color: _primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Slider(
                value: value,
                min: 1,
                max: 5,
                divisions: 4,
                activeColor: _primary,
                inactiveColor: _primary.withOpacity(0.2),
                label: value.round().toString(),
                onChanged: onChanged,
              ),
            ),
            Container(
              width: 40,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: _primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  value.round().toString(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: const Text('Give Feedback'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FeedbackHistoryPage()),
              );
            },
          ),
        ],
      ),
      body: _userEmail == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Info Card
              Container(
                padding: const EdgeInsets.all(16),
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
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: _primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_rounded,
                        color: _primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _userName ?? 'User',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            _userEmail ?? '',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: const Text(
                        'Verified',
                        style: TextStyle(fontSize: 10, color: Colors.green),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Canteen Selection
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.orange.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Ratings Section
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.orange.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rate Your Experience',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 16),
                    _buildRatingRow('Food Quality', _foodQualityRating, (v) {
                      setState(() => _foodQualityRating = v);
                    }),
                    const SizedBox(height: 16),
                    _buildRatingRow('Service Speed', _serviceSpeedRating, (v) {
                      setState(() => _serviceSpeedRating = v);
                    }),
                    const SizedBox(height: 16),
                    _buildRatingRow('Cleanliness', _cleanlinessRating, (v) {
                      setState(() => _cleanlinessRating = v);
                    }),
                    const SizedBox(height: 16),
                    _buildRatingRow('Value for Money', _valueForMoneyRating, (v) {
                      setState(() => _valueForMoneyRating = v);
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Feedback Questions
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.orange.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tell Us More',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 16),

                    // What issue did you face?
                    const Text(
                      'What issue did you face? (Optional)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedIssue,
                          hint: const Text('Select an issue'),
                          isExpanded: true,
                          icon: Icon(Icons.arrow_drop_down, color: _primary),
                          items: _issueOptions.map((issue) {
                            return DropdownMenuItem(
                              value: issue,
                              child: Text(issue),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() => _selectedIssue = value);
                          },
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Favorite Dish
                    TextFormField(
                      controller: _favoriteDishController,
                      decoration: InputDecoration(
                        labelText: 'Your favorite dish from our canteen',
                        hintText: 'e.g., Masala Dosa, Biryani, Coffee...',
                        prefixIcon: Icon(Icons.favorite_border, color: _primary),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _primary),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Suggestions
                    TextFormField(
                      controller: _suggestionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Suggestions for improvement',
                        hintText: 'Share your ideas to help us serve you better...',
                        alignLabelWithHint: true,
                        prefixIcon: Icon(Icons.lightbulb_outline, color: _primary),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _primary),
                        ),
                      ),
                      validator: (value) {
                        if (value != null && value.length > 500) {
                          return 'Suggestion cannot exceed 500 characters';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Would you recommend?
                    const Text(
                      'Would you recommend us to friends?',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _recommendOption(
                            label: 'Yes',
                            icon: Icons.thumb_up_rounded,
                            isSelected: _wouldRecommend == true,
                            onTap: () => setState(() => _wouldRecommend = true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _recommendOption(
                            label: 'No',
                            icon: Icons.thumb_down_rounded,
                            isSelected: _wouldRecommend == false,
                            onTap: () => setState(() => _wouldRecommend = false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitFeedback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                      : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Submit Feedback',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Thank you note
              Center(
                child: Text(
                  'Your feedback helps us improve! ❤️',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade400,
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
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

  Widget _recommendOption({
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
}

// ────────────────────────────────────────────────────────────
// Feedback History Page - View user's past feedback
// ────────────────────────────────────────────────────────────
class FeedbackHistoryPage extends StatelessWidget {
  const FeedbackHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('User not logged in')));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: const Text('My Feedback'),
        backgroundColor: const Color(0xFFFF6B35),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('feedback')
            .where('userId', isEqualTo: user.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.feedback_outlined, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    'No feedback submitted yet',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your feedback history will appear here',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                  ),
                ],
              ),
            );
          }

          final feedbacks = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: feedbacks.length,
            itemBuilder: (context, index) {
              final data = feedbacks[index].data() as Map<String, dynamic>;
              final ratings = data['ratings'] as Map<String, dynamic>?;
              final avgRating = data['averageRating'] as double? ?? 0;
              final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.orange.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: data['canteenType'] == 'cse'
                                ? const Color(0xFFFF6B35).withOpacity(0.1)
                                : Colors.brown.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            data['canteenType'] == 'cse' ? 'CSE Canteen' : 'Cafe',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: data['canteenType'] == 'cse'
                                  ? const Color(0xFFFF6B35)
                                  : Colors.brown,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          createdAt != null
                              ? DateFormat('dd MMM yyyy').format(createdAt)
                              : 'Unknown',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildRatingChip('Overall', avgRating),
                        _buildRatingChip('Food', ratings?['foodQuality'] ?? 0),
                        _buildRatingChip('Service', ratings?['serviceSpeed'] ?? 0),
                        _buildRatingChip('Cleanliness', ratings?['cleanliness'] ?? 0),
                        _buildRatingChip('Value', ratings?['valueForMoney'] ?? 0),
                      ],
                    ),
                    if (data['favoriteDish'] != null && data['favoriteDish'].toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          children: [
                            const Icon(Icons.favorite, size: 14, color: Colors.red),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Favorite: ${data['favoriteDish']}',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (data['suggestions'] != null && data['suggestions'].toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          data['suggestions'],
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (data['status'] != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: data['status'] == 'Reviewed'
                              ? Colors.green.shade50
                              : Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          data['status'],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: data['status'] == 'Reviewed' ? Colors.green : Colors.orange,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildRatingChip(String label, double rating) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 12, color: Colors.amber),
          const SizedBox(width: 4),
          Text(
            '$label: ${rating.toStringAsFixed(1)}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}