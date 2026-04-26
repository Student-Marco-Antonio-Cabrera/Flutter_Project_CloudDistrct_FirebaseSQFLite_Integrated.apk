import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'providers/auth_provider.dart';
import 'providers/app_settings_provider.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/buy_screen.dart';
import 'screens/checkout_screen.dart';   // ← added
import 'screens/thank_you_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/profile_edit_screen.dart';
import 'screens/addresses_screen.dart';
import 'screens/toc_screen.dart';
import 'screens/my_orders_screen.dart';
import 'screens/privacy_settings_screen.dart';
import 'screens/product_details_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/admin/inventory_management_screen.dart';
import 'screens/admin/admin_orders_screen.dart';
import 'screens/admin/admin_order_detail_screen.dart';
import 'screens/age_verification_screen.dart';

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsProvider>();
    return BlocListener<AuthProvider, int>(
      listener: (context, state) {
        final auth = context.read<AuthProvider>();
        if (auth.isLoggedIn) return;
        final routeName = ModalRoute.of(context)?.settings.name;
        final authRoutes = {
          SplashScreen.routeName,
          LoginScreen.routeName,
          RegisterScreen.routeName,
        };
        if (!authRoutes.contains(routeName)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.of(context).pushNamedAndRemoveUntil(
              LoginScreen.routeName,
              (route) => false,
            );
          });
        }
      },
      child: MaterialApp(
        title: 'Cloud District',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: settings.themeMode,
        initialRoute: SplashScreen.routeName,
        routes: {
          SplashScreen.routeName: (_) => const SplashScreen(),
          LoginScreen.routeName: (_) => const LoginScreen(),
          RegisterScreen.routeName: (_) => const RegisterScreen(),
          HomeScreen.routeName: (_) => const HomeScreen(),
          CartScreen.routeName: (_) => const CartScreen(),
          BuyScreen.routeName: (_) => const BuyScreen(),
          CheckoutScreen.routeName: (_) => const CheckoutScreen(),  // ← added
          ThankYouScreen.routeName: (_) => const ThankYouScreen(),
          ProfileScreen.routeName: (_) => const ProfileScreen(),
          ProfileEditScreen.routeName: (_) => const ProfileEditScreen(),
          AddressesScreen.routeName: (_) => const AddressesScreen(),
          MyOrdersScreen.routeName: (_) => const MyOrdersScreen(),
          PrivacySettingsScreen.routeName: (_) => const PrivacySettingsScreen(),
          ProductDetailsScreen.routeName: (_) => const ProductDetailsScreen(),
          AdminDashboardScreen.routeName: (_) => const AdminDashboardScreen(),
          InventoryManagementScreen.routeName: (_) =>
              const InventoryManagementScreen(),
          AdminOrdersScreen.routeName: (_) => const AdminOrdersScreen(),
          AgeVerificationScreen.routeName: (_) => const AgeVerificationScreen(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == '/toc') {
            return MaterialPageRoute(builder: (_) => const TocScreen());
          }
          if (settings.name == AdminOrderDetailScreen.routeName) {
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const AdminOrderDetailScreen(),
            );
          }
          return null;
        },
      ),
    );
  }
}