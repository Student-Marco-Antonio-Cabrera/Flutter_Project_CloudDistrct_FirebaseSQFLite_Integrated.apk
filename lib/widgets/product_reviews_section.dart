/// ProductReviewsSection widget — drop into product_details_screen.dart.
///
/// Usage:
///   ProductReviewsSection(
///     productId: product.id,
///     currentUserId: auth.user?.id,
///     currentUserName: auth.user?.displayName ?? 'Anonymous',
///     currentUserPhotoUrl: auth.user?.profileImagePath,
///   )
library;

import 'package:flutter/material.dart';
import '../models/review.dart';
import '../repositories/review_repository.dart';

class ProductReviewsSection extends StatefulWidget {
  const ProductReviewsSection({
    super.key,
    required this.productId,
    required this.currentUserId,
    required this.currentUserName,
    this.currentUserPhotoUrl,
  });

  final String productId;
  final String? currentUserId;
  final String currentUserName;
  final String? currentUserPhotoUrl;

  @override
  State<ProductReviewsSection> createState() => _ProductReviewsSectionState();
}

class _ProductReviewsSectionState extends State<ProductReviewsSection> {
  final ReviewRepository _repo = ReviewRepository();
  List<Review> _reviews = [];
  bool _loading = true;
  bool _showForm = false;
  String? _existingReviewId;

  double _draftRating = 5;
  final _commentController = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // Explicitly type the returned list to avoid dynamic inference issues
      final List<Review> reviews = await _repo.getReviews(widget.productId);
      if (!mounted) return;

      final userId = widget.currentUserId;
      if (userId != null) {
        final existing = reviews.where((r) => r.userId == userId).firstOrNull;
        if (existing != null) {
          _existingReviewId = existing.id;
          _draftRating = existing.rating;
          _commentController.text = existing.comment;
        }
      }
      setState(() {
        _reviews = reviews;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final userId = widget.currentUserId;
    if (userId == null) return;
    if (_commentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write a comment.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final review = Review(
        id: '${userId}_${widget.productId}',
        productId: widget.productId,
        userId: userId,
        userDisplayName: widget.currentUserName,
        rating: _draftRating,
        comment: _commentController.text.trim(),
        createdAt: DateTime.now(),
        userPhotoUrl: widget.currentUserPhotoUrl,
        verifiedPurchase: false,
      );
      await _repo.saveReview(review);
      await _load();
      if (mounted) {
        setState(() => _showForm = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Review submitted!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit review: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteReview() async {
    final userId = widget.currentUserId;
    if (userId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete review?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repo.deleteReview(productId: widget.productId, userId: userId);
      _commentController.clear();
      _draftRating = 5;
      _existingReviewId = null;
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  double get _avgRating {
    if (_reviews.isEmpty) return 0;
    return _reviews.fold<double>(0, (total, r) => total + r.rating) / _reviews.length;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLoggedIn = widget.currentUserId != null;
    final hasReviewed = _existingReviewId != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: Row(
            children: [
              const Text(
                'Reviews',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              if (_reviews.isNotEmpty) ...[
                _StarRow(rating: _avgRating, size: 16),
                const SizedBox(width: 6),
                Text(
                  '${_avgRating.toStringAsFixed(1)} (${_reviews.length})',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Write / Edit review button
        if (isLoggedIn)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showForm = !_showForm),
                  icon: Icon(_showForm ? Icons.close : Icons.rate_review),
                  label: Text(hasReviewed ? 'Edit my review' : 'Write a review'),
                ),
                if (hasReviewed) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    color: theme.colorScheme.error,
                    onPressed: _deleteReview,
                    tooltip: 'Delete my review',
                  ),
                ],
              ],
            ),
          ),

        // Review form
        if (_showForm && isLoggedIn)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Your rating',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _InteractiveStars(
                    rating: _draftRating,
                    onRatingChanged: (r) => setState(() => _draftRating = r),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _commentController,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'Your comment',
                      hintText: 'Share your experience…',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                      label: Text(_submitting ? 'Submitting…' : 'Submit Review'),
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 12),

        // Review list
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_reviews.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'No reviews yet. Be the first!',
              style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
            ),
          )
        else
          ...(_reviews.map((review) => _ReviewTile(
                review: review,
                isOwn: review.userId == widget.currentUserId,
              ))),
      ],
    );
  }
}

// ── Star row (read-only) ───────────────────────────────────────────────────────
class _StarRow extends StatelessWidget {
  const _StarRow({required this.rating, this.size = 18});
  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final full = i < rating.floor();
        final half = !full && i < rating;
        return Icon(
          full
              ? Icons.star_rounded
              : half
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
          color: Colors.amber,
          size: size,
        );
      }),
    );
  }
}

// ── Interactive star selector ──────────────────────────────────────────────────
class _InteractiveStars extends StatelessWidget {
  const _InteractiveStars({
    required this.rating,
    required this.onRatingChanged,
  });
  final double rating;
  final ValueChanged<double> onRatingChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < rating;
        return GestureDetector(
          onTap: () => onRatingChanged((i + 1).toDouble()),
          child: Icon(
            filled ? Icons.star_rounded : Icons.star_outline_rounded,
            color: Colors.amber,
            size: 36,
          ),
        );
      }),
    );
  }
}

// ── Single review tile ─────────────────────────────────────────────────────────
class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review, required this.isOwn});
  final Review review;
  final bool isOwn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isOwn
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.3)
              : Colors.black12,
          borderRadius: BorderRadius.circular(12),
          border: isOwn
              ? Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.5))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: review.userPhotoUrl != null
                      ? NetworkImage(review.userPhotoUrl!)
                      : null,
                  child: review.userPhotoUrl == null
                      ? Text(
                          review.userDisplayName.isNotEmpty
                              ? review.userDisplayName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            review.userDisplayName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (isOwn) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Text(
                                'You',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                          if (review.verifiedPurchase) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified, size: 14, color: Colors.green),
                          ],
                        ],
                      ),
                      _StarRow(rating: review.rating, size: 14),
                    ],
                  ),
                ),
                Text(
                  _shortDate(review.createdAt),
                  style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                ),
              ],
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(review.comment, style: const TextStyle(height: 1.45)),
            ],
          ],
        ),
      ),
    );
  }

  String _shortDate(DateTime d) {
    const m = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${m[d.month - 1]} ${d.day}, ${d.year}';
  }
}