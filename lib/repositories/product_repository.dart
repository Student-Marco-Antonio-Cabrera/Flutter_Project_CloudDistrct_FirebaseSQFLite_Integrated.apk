import 'dart:developer' as developer;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/products.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import 'firestore_mappers.dart';
import 'firestore_paths.dart';
import '../utils/constants.dart';
 
class ProductRepository {
  final FirebaseFirestore _firestore;
 
  ProductRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;
 
  /// Seeds Firestore catalog only if empty.
  Future<void> seedRemoteCatalogIfEmpty() async {
    final snapshot = await _firestore.collection('products').limit(1).get();
    if (snapshot.docs.isEmpty) {
      developer.log('Seeding products to Firestore...');
      await Future.wait(
        mockProducts.map((product) async {
          await _firestore.doc(FirestorePaths.product(product.id))
              .set(FirestoreMappers.productDocument(product));
        }),
      );
      developer.log('Products seeded.');
    }
  }
 
  /// Real-time catalog stream - paginated first page.
  Stream<List<Product>> watchCatalog() {
    return _firestore
        .collection('products')
        .orderBy('name')
        .limit(kDefaultPageSize)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => FirestoreMappers.productFromFirestore(doc.data(), documentId: doc.id))
            .toList());
  }
 
  /// Load full catalog or next page.
  Future<List<Product>> loadCatalog({DocumentSnapshot? startAfter}) async {
    Query query = _firestore.collection('products').orderBy('name').limit(kDefaultPageSize);
    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }
    final snapshot = await query.get();
    return snapshot.docs
        .map((doc) => FirestoreMappers.productFromFirestore(doc.data() as Map<String, dynamic>, documentId: doc.id))
        .toList();
  }
 
  /// Admin stock update transaction.
  Future<void> updateStock(String productId, int newStock) async {
    if (newStock < 0) throw ArgumentError('Stock cannot be negative');
    await _firestore.runTransaction((transaction) async {
      final docRef = _firestore.doc(FirestorePaths.product(productId));
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw StateError('Product $productId not found');
      transaction.update(docRef, {'stock': newStock});
    });
  }
 
  /// Transactional stock adjustment.
  Future<int> adjustStock(String productId, int delta) async {
    return await _firestore.runTransaction<int>((transaction) async {
      final docRef = _firestore.doc(FirestorePaths.product(productId));
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw StateError('Product $productId not found');
      
      final currentStock = (snapshot.data()?['stock'] as num?)?.toInt() ?? 0;
      final newStock = (currentStock + delta).clamp(0, 999999);
      transaction.update(docRef, {'stock': newStock});
      return newStock;
    });
  }
 
  /// Deduct stock for completed order (transactional + pre-check).
  Future<void> deductStockForOrder(List<CartItem> items) async {
    await _firestore.runTransaction((transaction) async {
      for (final item in items) {
        final docRef = _firestore.doc(FirestorePaths.product(item.productId));
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw StateError('Product ${item.productId} (${item.productName}) not found');
        }
        final stock = (snapshot.data()?['stock'] as num?)?.toInt() ?? 0;
        if (stock < item.quantity) {
          throw StateError('Insufficient stock for ${item.productName}: $stock available, need ${item.quantity}');
        }
        transaction.update(docRef, {'stock': FieldValue.increment(-item.quantity)});
      }
    });
  }
}
 