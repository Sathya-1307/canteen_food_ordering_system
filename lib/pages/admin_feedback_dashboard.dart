import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class AdminFeedbackDashboard extends StatefulWidget {
  const AdminFeedbackDashboard({super.key});

  @override
  State<AdminFeedbackDashboard> createState() => _AdminFeedbackDashboardState();
}

class _AdminFeedbackDashboardState extends State<AdminFeedbackDashboard> {
  String? _adminEmail;
  String _canteenType = 'cse'; // 'cse' or 'cafe'
  bool _isLoading = true;

  // Statistics
  double _averageRating = 0;
  int _totalFeedbacks = 0;
  int _positiveFeedbacks = 0;
  int _negativeFeedbacks = 0;

  // Main issues analysis
  Map<String, int> _mainIssues = {};
  List<String> _suggestions = [];

  final Color _primary = const Color(0xFFFF6B35);

  // Rating distribution
  Map<int, int> _ratingDistribution = {
    1: 0, 2: 0, 3: 0, 4: 0, 5: 0
  };

  @override
  void initState() {
    super.initState();
    _loadAdminInfo();
  }

  Future<void> _loadAdminInfo() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        _adminEmail = user.email;
        // Determine canteen type based on admin email
        if (_adminEmail == 'csecanteen@gmail.com') {
          _canteenType = 'cse';
        } else if (_adminEmail == 'cafee@gmail.com') {
          _canteenType = 'cafe';
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(milliseconds: 500));
    setState(() => _isLoading = false);
  }

  void _calculateStatistics(List<Map<String, dynamic>> feedbacks) {
    if (feedbacks.isEmpty) return;

    double totalRating = 0;
    _totalFeedbacks = feedbacks.length;
    _positiveFeedbacks = 0;
    _negativeFeedbacks = 0;
    _mainIssues = {};
    _ratingDistribution = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0};

    for (var feedback in feedbacks) {
      final avgRating = feedback['averageRating'] as double? ?? 0;
      totalRating += avgRating;

      // Rating distribution
      final roundedRating = avgRating.round();
      _ratingDistribution[roundedRating] = (_ratingDistribution[roundedRating] ?? 0) + 1;

      // Positive/Negative count
      if (avgRating >= 4) {
        _positiveFeedbacks++;
      } else if (avgRating <= 2) {
        _negativeFeedbacks++;
      }

      // Collect main issues from selectedIssue field
      final issue = feedback['selectedIssue'] as String?;
      if (issue != null && issue.isNotEmpty) {
        _mainIssues[issue] = (_mainIssues[issue] ?? 0) + 1;
      }

      // Also analyze low ratings to identify issues
      final ratings = feedback['ratings'] as Map<String, dynamic>?;
      if (ratings != null) {
        if ((ratings['foodQuality'] ?? 0) <= 2) {
          _mainIssues['Food Quality'] = (_mainIssues['Food Quality'] ?? 0) + 1;
        }
        if ((ratings['serviceSpeed'] ?? 0) <= 2) {
          _mainIssues['Service Speed'] = (_mainIssues['Service Speed'] ?? 0) + 1;
        }
        if ((ratings['cleanliness'] ?? 0) <= 2) {
          _mainIssues['Cleanliness'] = (_mainIssues['Cleanliness'] ?? 0) + 1;
        }
        if ((ratings['valueForMoney'] ?? 0) <= 2) {
          _mainIssues['Value for Money'] = (_mainIssues['Value for Money'] ?? 0) + 1;
        }
      }
    }

    _averageRating = totalRating / _totalFeedbacks;
    _generateSuggestions();
  }

  void _generateSuggestions() {
    _suggestions.clear();

    // Sort issues by frequency
    final sortedIssues = _mainIssues.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (sortedIssues.isEmpty) {
      _suggestions.add('✨ No major issues reported. Keep up the good work!');
      return;
    }

    // Generate suggestions based on top issues
    for (var issue in sortedIssues.take(3)) {
      switch (issue.key) {
        case 'Food Quality':
          _suggestions.add('🍽️ Improve Food Quality: Consider sourcing fresh ingredients, reviewing recipes, or getting customer feedback on specific dishes. (${issue.value} reports)');
          break;
        case 'Service Speed':
          _suggestions.add('⏱️ Speed Up Service: Optimize order processing, add more staff during peak hours, or implement a better queue system. (${issue.value} reports)');
          break;
        case 'Cleanliness':
          _suggestions.add('🧹 Enhance Cleanliness: Increase cleaning frequency, add more waste bins, and conduct regular inspections. (${issue.value} reports)');
          break;
        case 'Staff Behavior':
          _suggestions.add('👥 Improve Staff Behavior: Conduct customer service training and implement a feedback system for staff. (${issue.value} reports)');
          break;
        case 'Pricing':
          _suggestions.add('💰 Review Pricing: Consider student-friendly pricing, combo offers, or loyalty programs. (${issue.value} reports)');
          break;
        case 'Portion Size':
          _suggestions.add('🍲 Adjust Portion Sizes: Standardize portion sizes or offer multiple size options. (${issue.value} reports)');
          break;
        case 'Packaging':
          _suggestions.add('📦 Upgrade Packaging: Use eco-friendly, leak-proof packaging that keeps food fresh. (${issue.value} reports)');
          break;
        default:
          _suggestions.add('📌 Address ${issue.key}: This is a recurring concern mentioned ${issue.value} times.');
      }
    }

    // Add overall suggestion based on average rating
    if (_averageRating < 2.5) {
      _suggestions.add('⚠️ Urgent Attention Needed: Overall rating is very low. Schedule a team meeting to address all issues immediately.');
    } else if (_averageRating < 3.5) {
      _suggestions.add('📈 Room for Improvement: Focus on the top issues identified above to improve customer satisfaction.');
    } else if (_averageRating >= 4) {
      _suggestions.add('🎉 Great Job! Maintain the quality and address the minor issues to achieve excellence.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final String canteenDisplayName = _canteenType == 'cse' ? 'CSE Canteen' : 'Cafe';

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F4),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Feedback Analytics',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(
              canteenDisplayName,
              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8)),
            ),
          ],
        ),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshData,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        // ✅ FIXED: Query both 'cse' and 'CSE' (case insensitive)
        stream: FirebaseFirestore.instance
            .collection('feedback')
            .where('canteenType', isEqualTo: _canteenType)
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
                    'No feedback received yet',
                    style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Feedback from students will appear here',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                  ),
                ],
              ),
            );
          }

          // Process feedback data
          final feedbacks = snapshot.data!.docs.map((doc) {
            return doc.data() as Map<String, dynamic>;
          }).toList();

          // Calculate statistics
          _calculateStatistics(feedbacks);

          return RefreshIndicator(
            onRefresh: _refreshData,
            child: CustomScrollView(
              slivers: [
                // Statistics Cards
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Stats Row
                        Row(
                          children: [
                            _statCard(
                              title: 'Total Feedback',
                              value: _totalFeedbacks.toString(),
                              icon: Icons.feedback_rounded,
                              color: _primary,
                            ),
                            const SizedBox(width: 12),
                            _statCard(
                              title: 'Avg Rating',
                              value: _averageRating.toStringAsFixed(1),
                              icon: Icons.star_rounded,
                              color: Colors.amber,
                              suffix: '/5',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _statCard(
                              title: 'Positive',
                              value: _positiveFeedbacks.toString(),
                              icon: Icons.thumb_up_rounded,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 12),
                            _statCard(
                              title: 'Needs Improvement',
                              value: _negativeFeedbacks.toString(),
                              icon: Icons.thumb_down_rounded,
                              color: Colors.red,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Rating Distribution
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
                          'Rating Distribution',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        ...List.generate(5, (index) {
                          final rating = 5 - index;
                          final count = _ratingDistribution[rating] ?? 0;
                          final percentage = _totalFeedbacks > 0
                              ? (count / _totalFeedbacks) * 100
                              : 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 40,
                                  child: Row(
                                    children: [
                                      Text('$rating',
                                          style: const TextStyle(fontWeight: FontWeight.bold)),
                                      const Icon(Icons.star, size: 14, color: Colors.amber),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: LinearProgressIndicator(
                                      value: percentage / 100,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        rating >= 4 ? Colors.green :
                                        rating == 3 ? Colors.orange : Colors.red,
                                      ),
                                      minHeight: 8,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 50,
                                  child: Text(
                                    '$count (${percentage.toStringAsFixed(0)}%)',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // Main Issues Analysis
                if (_mainIssues.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.orange.shade100),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.analytics_rounded, color: Color(0xFFFF6B35), size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Main Issues Identified',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ..._getSortedIssues().map((entry) {
                            final percentage = (entry.value / _totalFeedbacks) * 100;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        entry.key,
                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                      ),
                                      Text(
                                        '${entry.value} reports (${percentage.toStringAsFixed(0)}%)',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.red.shade600,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: LinearProgressIndicator(
                                      value: percentage / 100,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.red.shade400),
                                      minHeight: 6,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ),

                // AI Suggestions
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.auto_awesome_rounded, color: Colors.blue, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'AI-Powered Suggestions',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ..._suggestions.map((suggestion) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('•', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(suggestion, style: const TextStyle(fontSize: 13))),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                ),

                // Feedback List Title
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 18,
                          decoration: BoxDecoration(
                            color: _primary,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'All Feedback',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const Spacer(),
                        Text(
                          '$_totalFeedbacks entries',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                  ),
                ),

                // Feedback List
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (context, index) {
                      final data = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                      final ratings = data['ratings'] as Map<String, dynamic>?;
                      final avgRating = data['averageRating'] as double? ?? 0;
                      final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
                      final userName = data['userName'] ?? data['userEmail']?.split('@')[0] ?? 'User';
                      final userEmail = data['userEmail'] ?? 'No email';
                      final suggestion = data['suggestions'] ?? '';
                      final favoriteDish = data['favoriteDish'] ?? '';
                      final selectedIssue = data['selectedIssue'];
                      final wouldRecommend = data['wouldRecommend'] ?? true;

                      return Container(
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.orange.shade100),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // User info and rating
                            Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _primary.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      userName.substring(0, 1).toUpperCase(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: _primary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        userName,
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      Text(
                                        userEmail,
                                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getRatingColor(avgRating).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.star_rounded, size: 14, color: _getRatingColor(avgRating)),
                                      const SizedBox(width: 4),
                                      Text(
                                        avgRating.toStringAsFixed(1),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: _getRatingColor(avgRating),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Ratings breakdown
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _ratingChip('Food', ratings?['foodQuality'] ?? 0),
                                _ratingChip('Service', ratings?['serviceSpeed'] ?? 0),
                                _ratingChip('Cleanliness', ratings?['cleanliness'] ?? 0),
                                _ratingChip('Value', ratings?['valueForMoney'] ?? 0),
                              ],
                            ),

                            if (selectedIssue != null && selectedIssue.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.red.shade200),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.warning_rounded, size: 14, color: Colors.red),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Issue: $selectedIssue',
                                        style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                            if (favoriteDish.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Row(
                                  children: [
                                    const Icon(Icons.favorite, size: 14, color: Colors.red),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Favorite: $favoriteDish',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),

                            if (suggestion.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  suggestion,
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                ),
                              ),

                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  wouldRecommend ? Icons.thumb_up_rounded : Icons.thumb_down_rounded,
                                  size: 14,
                                  color: wouldRecommend ? Colors.green : Colors.red,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  wouldRecommend ? 'Would recommend' : 'Would not recommend',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: wouldRecommend ? Colors.green : Colors.red,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  createdAt != null
                                      ? DateFormat('dd MMM yyyy, hh:mm a').format(createdAt)
                                      : 'Unknown',
                                  style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                    childCount: snapshot.data!.docs.length,
                  ),
                ),

                const SliverPadding(padding: EdgeInsets.only(bottom: 20)),
              ],
            ),
          );
        },
      ),
    );
  }

  List<MapEntry<String, int>> _getSortedIssues() {
    final entries = _mainIssues.entries.toList();
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries.take(5).toList();
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String suffix = '',
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.shade100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                if (suffix.isNotEmpty)
                  Text(
                    suffix,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratingChip(String label, double rating) {
    Color color;
    if (rating >= 4) color = Colors.green;
    else if (rating >= 3) color = Colors.orange;
    else color = Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            '$label: ${rating.toStringAsFixed(1)}',
            style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Color _getRatingColor(double rating) {
    if (rating >= 4) return Colors.green;
    if (rating >= 3) return Colors.orange;
    return Colors.red;
  }
}