import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import '../models/cart_item.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';
import '../services/connectivity_service.dart';
import 'firestore_mappers.dart';
import 'firestore_paths.dart';

class CartRepository {
  CartRepository({
    FirebaseFirestore? firestore,
    DatabaseService? databaseService,
    SyncService? syncService,
    ConnectivityService? connectivityService,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _databaseService = databaseService ?? DatabaseService.instance,
       _syncService = syncService ?? SyncService(firestore: firestore, databaseService: databaseService),
       _connectivity = connectivityService ?? ConnectivityService();

  final FirebaseFirestore _firestore;
  final DatabaseService _databaseService;
  final SyncService _syncService;
  final ConnectivityService _connectivity;

  Future<List<CartItem>> loadLocalCart() => _databaseService.getCartItems();

  Future<List<CartItem>> syncFromRemote(firebase_auth.User authUser) async {
    if (!_connectivity.isOnline) {
      return await loadLocalCart();
    }
    final snapshot = await _firestore
        .collection('${FirestorePaths.user(authUser.uid)}/cart')
        .get();
    final items = snapshot.docs
        .map((doc) => FirestoreMappers.cartItemFromFirestore(doc.data()))
        .toList(growable: false);

    await _databaseService.replaceCartItems(items);

    return items;
  }

  Future<void> saveCartForUser({
    required firebase_auth.User authUser,
    required List<CartItem> previousItems,
    required List<CartItem> currentItems,
  }) async {
    // Local mirror always (offline support)
    await _databaseService.replaceCartItems(currentItems);

    // Skip remote if offline
    if (!_connectivity.isOnline) return;

    final previousIds = previousItems
        .map(FirestoreMappers.cartDocumentId)
        .toSet();
    final currentById = <String, CartItem>{};

    for (final item in currentItems) {
      currentById[FirestoreMappers.cartDocumentId(item)] = item;
    }

    for (final documentId in previousIds.difference(currentById.keys.toSet())) {
      try {
        await _firestore.doc(FirestorePaths.cart(authUser.uid, documentId)).delete();
      } catch (e) {
        await _syncService.writeThroughDelete(
          documentPath: FirestorePaths.cart(authUser.uid, documentId),
          userUid: authUser.uid,
        );
      }
    }

    for (final entry in currentById.entries) {
      try {
        await _firestore.doc(FirestorePaths.cart(authUser.uid, entry.key)).set(
          FirestoreMappers.cartDocument(entry.value, userId: authUser.uid),
        );
      } catch (e) {
        await _syncService.writeThroughSet(
          documentPath: FirestorePaths.cart(authUser.uid, entry.key),
          data: FirestoreMappers.cartDocument(entry.value, userId: authUser.uid),
          userUid: authUser.uid,
        );
      }
    }
  }

  Future<void> replaceCartForUser({
    required firebase_auth.User authUser,
    required List<CartItem> items,
  }) async {
    await _databaseService.replaceCartItems(items);

    if (!_connectivity.isOnline) return;

    final desiredIds = items.map(FirestoreMappers.cartDocumentId).toSet();

    try {
      final remoteSnapshot = await _firestore
          .collection('${FirestorePaths.user(authUser.uid)}/cart')
          .get();
      for (final document in remoteSnapshot.docs) {
        if (!desiredIds.contains(document.id)) {
          await _syncService.writeThroughDelete(
            documentPath: FirestorePaths.cart(authUser.uid, document.id),
            userUid: authUser.uid,
          );
        }
      }
    } catch (_) {}

    for (final item in items) {
      final documentId = FirestoreMappers.cartDocumentId(item);
      await _syncService.writeThroughSet(
        documentPath: FirestorePaths.cart(authUser.uid, documentId),
        data: FirestoreMappers.cartDocument(item, userId: authUser.uid),
        userUid: authUser.uid,
      );
    }
  }

  Future<void> clearCartForUser(firebase_auth.User authUser) async {
    final localItems = await _databaseService.getCartItems();
    await _databaseService.clearCart();

    for (final item in localItems) {
      await _syncService.writeThroughDelete(
        documentPath: FirestorePaths.cart(
          authUser.uid,
          FirestoreMappers.cartDocumentId(item),
        ),
        userUid: authUser.uid,
      );
    }
  }
}
