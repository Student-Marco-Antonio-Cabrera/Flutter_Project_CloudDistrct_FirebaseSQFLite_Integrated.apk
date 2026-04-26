// lib/repositories/review_repository.dart
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/review.dart';

class ReviewRepository {
  ReviewRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _reviewsCol(String productId) =>
      _firestore.collection('products').doc(productId).collection('reviews');

  Future<List<Review>> getReviews(String productId) async {
    final snapshot = await _reviewsCol(productId)
        .orderBy('createdAt', descending: true)
        .get();
    return snapshot.docs
        .map((doc) => Review.fromJson({'id': doc.id, ...doc.data()}))  // removed !
        .toList();
  }

  Stream<List<Review>> streamReviews(String productId) =>
      _reviewsCol(productId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => Review.fromJson({'id': doc.id, ...doc.data()}))  // removed ?? {}
              .toList());

  Future<void> saveReview(Review review) async {
    final docId = '${review.userId}_${review.productId}';
    await _reviewsCol(review.productId)
        .doc(docId)
        .set(review.toJson()..['updatedAt'] = DateTime.now().toUtc().toIso8601String());
  }

  Future<void> deleteReview({
    required String productId,
    required String userId,
  }) async {
    final docId = '${userId}_$productId';
    await _reviewsCol(productId).doc(docId).delete();
  }

  Future<bool> hasReviewed({
    required String productId,
    required String userId,
  }) async {
    final docId = '${userId}_$productId';
    final doc = await _reviewsCol(productId).doc(docId).get();
    return doc.exists;
  }

  Future<double> getAverageRating(String productId) async {
    final reviews = await getReviews(productId);
    if (reviews.isEmpty) return 0;
    final total = reviews.fold<double>(0, (totalSum, r) => totalSum + r.rating); // renamed sum
    return total / reviews.length;
  }
}