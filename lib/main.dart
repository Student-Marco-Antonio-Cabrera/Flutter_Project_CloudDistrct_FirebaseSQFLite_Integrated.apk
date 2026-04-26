import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:async';
import 'app.dart';
import 'firebase_options.dart';
import 'providers/app_settings_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/order_provider.dart';
import 'providers/user_profile_provider.dart';
import 'providers/admin_provider.dart';
import 'providers/inventory_provider.dart';
import 'repositories/app_repositories.dart';
import 'repositories/cart_repository.dart';
import 'services/app_sync_bootstrap.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';   // ← NEW
 
late final AppSyncBootstrap _appSyncBootstrap;
 
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureDatabaseFactory();
 
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
 
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('INIT: Firebase initialized successfully');
 
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    debugPrint('INIT: Firestore offline persistence disabled');
 
    // ← Initialize push notifications
    await NotificationService.instance.init();   // ← NEW
  } catch (e, stackTrace) {
    debugPrint('INIT: Firebase init FAILED: $e');
    debugPrint('Stack trace: $stackTrace');
    rethrow;
  }
 
  unawaited(DatabaseService.instance.init().catchError((e) {
    debugPrint('INIT: Database non-fatal error: $e');
  }));
 
  late SharedPreferences prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    debugPrint('INIT: SharedPreferences OK');
  } catch (e, stackTrace) {
    debugPrint('INIT: SharedPreferences FAILED: $e');
    debugPrint('Stack trace: $stackTrace');
    prefs = await SharedPreferences.getInstance();
  }
 
  final repositories = AppRepositories(
    databaseService: DatabaseService.instance,
  );
 
  try {
    await repositories.productRepository.seedRemoteCatalogIfEmpty();
    debugPrint('INIT: Product seeding OK');
  } catch (e) {
    debugPrint('INIT: Product seeding FAILED: $e');
  }
 
  final AuthProvider authCubit = AuthProvider(prefs);
 
  _appSyncBootstrap = AppSyncBootstrap(
    syncService: repositories.syncService,
    migrationService: repositories.migrationService,
    userProfileRepository: repositories.userProfileRepository,
    cartRepository: repositories.cartRepository,
    orderRepository: repositories.orderRepository,
  );
 
  try {
    _appSyncBootstrap.start();
    debugPrint('INIT: AppSyncBootstrap started');
  } catch (e) {
    debugPrint('INIT: AppSyncBootstrap FAILED: $e');
  }
 
  runZonedGuarded(() {
    FlutterError.onError = (details) => FlutterError.presentError(details);
    runApp(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: repositories.databaseService),
          RepositoryProvider.value(value: repositories.syncService),
          RepositoryProvider.value(value: repositories.productRepository),
          RepositoryProvider.value(value: repositories.userProfileRepository),
          RepositoryProvider.value(value: repositories.cartRepository),
          RepositoryProvider.value(value: repositories.orderRepository),
          RepositoryProvider.value(value: repositories.migrationService),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: authCubit),
            BlocProvider(
              create: (context) => CartProvider(
                prefs,
                authProvider: context.read<AuthProvider>(),
                cartRepository: context.read<CartRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => OrderProvider(
                authProvider: context.read<AuthProvider>(),
              ),
            ),
            BlocProvider(
              create: (context) => AdminProvider(
                authProvider: context.read<AuthProvider>(),
                orderProvider: context.read<OrderProvider>(),
              ),
            ),
            BlocProvider(
              create: (context) => InventoryProvider(
                productRepository: context.read(),
                authProvider: context.read<AuthProvider>(),
              ),
            ),
            BlocProvider(create: (_) => AppSettingsProvider(prefs)),
            BlocProvider(create: (_) => UserProfileProvider(prefs, authCubit)),
          ],
          child: const App(),
        ),
      ),
    );
  }, (error, stackTrace) {
    debugPrint('Uncaught error: $error');
    debugPrint('Stack trace: $stackTrace');
  });
}
 
void _configureDatabaseFactory() {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}