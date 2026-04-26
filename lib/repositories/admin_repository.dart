import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../models/order.dart';
import 'firestore_mappers.dart';

class AdminRepository {
  AdminRepository({FirebaseFirestore? firestore}) 
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Stream ALL orders across all users for admin dashboard
  Stream<QuerySnapshot> streamAllOrders() {
    return _firestore
      .collectionGroup('orders')
      .orderBy('createdAt', descending: true)
      .snapshots();
  }

  /// Update order status (admin only - rules enforced server-side)
  Future<void> updateOrderStatus({
    required String userId,
    required String orderId, 
    required String status, // 'placed' | 'preparing' | etc.
  }) async {
    await _firestore
      .doc('users/$userId/orders/$orderId')
      .update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
  }

  /// Map Firestore document to Order model (used by admin streams)
  Order fromFirestore(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return FirestoreMappers.orderFromFirestore(data, documentId: doc.id);
  }
}


