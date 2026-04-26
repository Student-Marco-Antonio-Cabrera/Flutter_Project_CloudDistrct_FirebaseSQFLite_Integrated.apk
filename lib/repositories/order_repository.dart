import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

import '../models/order.dart';

import 'firestore_mappers.dart';
import 'firestore_paths.dart';

class OrderRepository {
  OrderRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;



  Future<List<Order>> syncFromRemote(firebase_auth.User authUser) async {
    // Online-only - no local sync needed
    final snapshot = await _firestore
        .collection('${FirestorePaths.user(authUser.uid)}/orders')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map(
          (doc) => FirestoreMappers.orderFromFirestore(
            doc.data(),
            documentId: doc.id,
          ),
        )
        .toList(growable: false);
  }

  Future<void> saveOrder({
    required firebase_auth.User authUser,
    required Order order,
  }) async {
    // Online-only ordering - no local fallback
    await _firestore
      .doc(FirestorePaths.order(authUser.uid, order.id))
      .set(
        FirestoreMappers.orderDocument(order, userId: authUser.uid),
      );
  }

  Future<void> updateOrderStatus({
    required firebase_auth.User authUser,
    required String orderId,
    required OrderStatus status,
  }) async {
    // Online-only status updates - no local fallback
    await _firestore.doc(FirestorePaths.order(authUser.uid, orderId)).update({
      'status': status.name,
      'updatedAt': DateTime.now().toUtc(),
    });
  }
}


