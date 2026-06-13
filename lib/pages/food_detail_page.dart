import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class FoodDetailPage extends StatefulWidget {
  final Map<String, dynamic> foodData;
  final String foodId;

  const FoodDetailPage({
    super.key,
    required this.foodData,
    required this.foodId,
  });

  @override
  State<FoodDetailPage> createState() => _FoodDetailPageState();
}

class _FoodDetailPageState extends State<FoodDetailPage> {
  int _selectedRating = 0;
  final TextEditingController _reviewController = TextEditingController();
  bool _isSubmitting = false;

  Future<void> _submitReview() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _selectedRating == 0) return;

    setState(() => _isSubmitting = true);

    await FirebaseFirestore.instance
        .collection('menu')
        .doc(widget.foodId)
        .collection('reviews')
        .add({
      'userEmail': user.email ?? 'Anonymous',
      'rating': _selectedRating,
      'comment': _reviewController.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    final reviewsSnap = await FirebaseFirestore.instance
        .collection('menu')
        .doc(widget.foodId)
        .collection('reviews')
        .get();

    double totalRating = 0;
    for (var doc in reviewsSnap.docs) {
      totalRating += (doc['rating'] ?? 0);
    }
    final avg = totalRating / reviewsSnap.docs.length;

    await FirebaseFirestore.instance
        .collection('menu')
        .doc(widget.foodId)
        .update({
      'averageRating': avg,
      'reviewCount': reviewsSnap.docs.length,
    });

    setState(() {
      _selectedRating = 0;
      _reviewController.clear();
      _isSubmitting = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Review submitted! Thank you."),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildRatingBar(int star, Map<int, int> distribution, int total) {
    final int count = distribution[star] ?? 0;
    final double fraction = total > 0 ? count / total : 0.0;

    Color barColor;
    if (star >= 4) {
      barColor = Colors.green;
    } else if (star == 3) {
      barColor = Colors.orange;
    } else {
      barColor = Colors.red;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '$star★',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
          SizedBox(
            width: 38,
            child: Text(
              '  ${(fraction * 100).round()}%',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarDisplay(double rating, {double size = 18}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        if (rating >= i + 1) {
          return Icon(Icons.star_rounded, color: Colors.amber, size: size);
        } else if (rating > i) {
          return Icon(Icons.star_half_rounded, color: Colors.amber, size: size);
        } else {
          return Icon(Icons.star_outline_rounded,
              color: Colors.grey.shade300, size: size);
        }
      }),
    );
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.foodData;
    final String name = data['name'] ?? 'Unknown';
    final double price = (data['price'] ?? 0).toDouble();
    final String image = data['image'] ?? '';
    final String description = data['description'] ?? 'No description available.';
    final String category = data['category'] ?? '';
    final String foodType = data['foodType'] ?? '';
    final String availableTime = data['availableTime'] ?? '';
    final double avgRating = (data['averageRating'] ?? 0.0).toDouble();
    final int reviewCount = data['reviewCount'] ?? 0;
    final bool isVeg = foodType == 'Veg';
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: CustomScrollView(
        slivers: [
          // ── Hero AppBar with FIXED image ──────────────────────────────────
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            backgroundColor: const Color(0xFF1A237E),
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // ✅ Fixed image — contained, not zoomed
                  image.isNotEmpty
                      ? Image.network(
                    image,
                    fit: BoxFit.contain, // ✅ Won't crop/zoom
                    color: Colors.black.withOpacity(0.05),
                    colorBlendMode: BlendMode.darken,
                    errorBuilder: (_, __, ___) => _placeholderHero(),
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded /
                              progress.expectedTotalBytes!
                              : null,
                          color: Colors.white,
                        ),
                      );
                    },
                  )
                      : _placeholderHero(),

                  // ✅ Gradient overlay at bottom for readability
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withOpacity(0.5),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Food Info Card ────────────────────────────────────────
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + Price
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A237E),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '₹${price.toStringAsFixed(0)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // ✅ Badges row
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          // Veg / Non-Veg
                          if (foodType.isNotEmpty)
                            _badge(
                              foodType,
                              isVeg ? Colors.green : Colors.red,
                              icon: Icons.circle,
                            ),

                          // Category
                          if (category.isNotEmpty)
                            _badge(category, const Color(0xFF3949AB),
                                bgColor: const Color(0xFFE8EAF6)),

                          // Available Time
                          if (availableTime.isNotEmpty)
                            _badge(availableTime, Colors.teal,
                                icon: Icons.access_time, bgColor: Colors.teal.shade50),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Rating summary
                      Row(
                        children: [
                          _buildStarDisplay(avgRating, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            avgRating.toStringAsFixed(1),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 17),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '($reviewCount ${reviewCount == 1 ? "rating" : "ratings"})',
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // ── Rating Distribution ───────────────────────────────────
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Rating breakdown',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 10),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('menu')
                            .doc(widget.foodId)
                            .collection('reviews')
                            .snapshots(),
                        builder: (context, snap) {
                          final Map<int, int> dist = {
                            5: 0, 4: 0, 3: 0, 2: 0, 1: 0
                          };
                          int total = 0;

                          if (snap.hasData) {
                            for (var doc in snap.data!.docs) {
                              final d = doc.data() as Map<String, dynamic>;
                              final int r = (d['rating'] as int?) ?? 0;
                              if (r >= 1 && r <= 5) {
                                dist[r] = (dist[r] ?? 0) + 1;
                                total++;
                              }
                            }
                          }

                          return Column(
                            children: [5, 4, 3, 2, 1]
                                .map((s) => _buildRatingBar(s, dist, total))
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // ── Description ───────────────────────────────────────────
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'About this item',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 14,
                          height: 1.7,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // ── Rate this item ────────────────────────────────────────
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Rate this item',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 12),

                      // Star selector
                      Row(
                        children: List.generate(5, (i) {
                          final int star = i + 1;
                          return GestureDetector(
                            onTap: () =>
                                setState(() => _selectedRating = star),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Icon(
                                star <= _selectedRating
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: Colors.amber,
                                size: 40,
                              ),
                            ),
                          );
                        }),
                      ),

                      if (_selectedRating > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          _ratingLabel(_selectedRating),
                          style: TextStyle(
                            color: Colors.amber.shade700,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),

                      TextField(
                        controller: _reviewController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Share your experience (optional)...',
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                            BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                                color: Color(0xFF1A237E), width: 1.5),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                            BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_selectedRating == 0 || _isSubmitting)
                              ? null
                              : _submitReview,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1A237E),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.shade200,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Text(
                            'Submit Review',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // ── Customer Reviews ──────────────────────────────────────
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer Reviews',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 12),

                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('menu')
                            .doc(widget.foodId)
                            .collection('reviews')
                            .orderBy('createdAt', descending: true)
                            .snapshots(),
                        builder: (context, snap) {
                          if (snap.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }

                          if (!snap.hasData || snap.data!.docs.isEmpty) {
                            return Container(
                              padding: const EdgeInsets.all(24),
                              alignment: Alignment.center,
                              child: Column(
                                children: [
                                  Icon(Icons.rate_review_outlined,
                                      size: 48,
                                      color: Colors.grey.shade300),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No reviews yet. Be the first!',
                                    style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 14),
                                  ),
                                ],
                              ),
                            );
                          }

                          return Column(
                            children: snap.data!.docs.map((doc) {
                              final d = doc.data() as Map<String, dynamic>;
                              final String email =
                                  (d['userEmail'] as String?) ?? 'Anonymous';
                              final String initials = email.length >= 2
                                  ? email.substring(0, 2).toUpperCase()
                                  : 'AN';
                              final int rating = (d['rating'] as int?) ?? 0;
                              final String comment =
                                  (d['comment'] as String?) ?? '';
                              final Timestamp? ts =
                              d['createdAt'] as Timestamp?;
                              final String timeStr = ts != null
                                  ? DateFormat('dd MMM yyyy')
                                  .format(ts.toDate())
                                  : '';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.grey.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 18,
                                          backgroundColor:
                                          const Color(0xFFE8EAF6),
                                          child: Text(
                                            initials,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF3949AB),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                email,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                                overflow:
                                                TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                timeStr,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        _buildStarDisplay(
                                          rating.toDouble(),
                                          size: 15,
                                        ),
                                      ],
                                    ),
                                    if (comment.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(
                                        comment,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.5,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Badge widget
  Widget _badge(String label, Color color,
      {IconData? icon, Color? bgColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor ?? color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Placeholder hero
  Widget _placeholderHero() {
    return Container(
      color: Colors.grey.shade200,
      child: const Center(
        child: Icon(Icons.fastfood, size: 80, color: Colors.grey),
      ),
    );
  }

  // ✅ Rating label
  String _ratingLabel(int rating) {
    switch (rating) {
      case 1: return '😞 Poor';
      case 2: return '😐 Fair';
      case 3: return '🙂 Good';
      case 4: return '😊 Very Good';
      case 5: return '🤩 Excellent!';
      default: return '';
    }
  }
}