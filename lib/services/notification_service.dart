// lib/services/notification_service.dart
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // added for token storage
import '../models/order.dart';  // <-- add this line

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('FCM background message: ${message.messageId}');
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('NOTIF: permission = ${settings.authorizationStatus}');

    final androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    final iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _localNotifications.initialize(
      InitializationSettings(android: androidInit, iOS: iosInit),
    );

    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            'order_updates',
            'Order Updates',
            description: 'Notifications about your Cloud District order status.',
            importance: Importance.high,
          ));
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        showLocalNotification(
          title: notification.title ?? 'Cloud District',
          body: notification.body ?? '',
          payload: message.data['orderId'] as String?,
        );
      }
    });

    final token = await _fcm.getToken();
    debugPrint('FCM token: $token');

    _fcm.onTokenRefresh.listen((newToken) {
      debugPrint('FCM token refreshed: $newToken');
    });

    _initialized = true;
    debugPrint('NOTIF: NotificationService initialized');
  }

  Future<void> saveFcmToken(String userId) async {
    try {
      final token = await _fcm.getToken();
      if (token == null) return;
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('fcmTokens')
          .doc(token)
          .set({'token': token, 'updatedAt': DateTime.now().toUtc()});
      debugPrint('NOTIF: FCM token saved for $userId: $token');
    } catch (e) {
      debugPrint('NOTIF: Failed to save FCM token: $e');
    }
  }

  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? payload,
    int id = 0,
  }) async {
    await _localNotifications.show(
      id,
      title,
      body,
      NotificationDetails(
        android: const AndroidNotificationDetails(
          'order_updates',
          'Order Updates',
          channelDescription: 'Notifications about your Cloud District order status.',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: payload,
    );
  }

  Future<void> notifyOrderStatusChanged({
    required String orderId,
    required String statusLabel,
    required String statusSubtitle,
  }) async {
    await showLocalNotification(
      title: 'Order Update — $statusLabel',
      body: statusSubtitle,
      payload: orderId,
      id: orderId.hashCode,
    );
  }

  void watchOrderStatus({
    required String userId,
    required String orderId,
  }) {
    _firestore
        .collection('users')
        .doc(userId)
        .collection('orders')
        .doc(orderId)
        .snapshots()
        .distinct()
        .listen((snapshot) {
      if (!snapshot.exists) return;
      final data = snapshot.data();
      if (data == null) return;
      final status = OrderStatusX.fromJsonValue(data['status'] as String?);
      notifyOrderStatusChanged(
        orderId: orderId,
        statusLabel: status.label,
        statusSubtitle: status.subtitle,
      );
    });
  }
}