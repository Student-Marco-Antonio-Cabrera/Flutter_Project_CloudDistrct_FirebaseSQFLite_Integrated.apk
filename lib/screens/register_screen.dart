import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../providers/auth_provider.dart';
import '../utils/app_error_handler.dart';
import '../utils/validators.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/toc_checkbox.dart';
import '../widgets/vape_shop_logo_image.dart';
import '../widgets/social_sign_in_buttons.dart';
 
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  static const String routeName = '/register';
  
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}
 
class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _tocAccepted = false;
  bool _isLoading = false;
 
  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _displayNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
 
  Future<void> _register() async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    
    if (!_tocAccepted) {
      messenger.showSnackBar(const SnackBar(content: Text('Please accept Terms & Conditions')));
      return;
    }
 
    if (!_formKey.currentState!.validate()) return;
 
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
 
    try {
      final success = await auth.register(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        displayName: _displayNameController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
      );

      if (!mounted) return;
      if (success) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        messenger.showSnackBar(SnackBar(content: Text(auth.errorMessage ?? 'Registration failed')));
      }
    } catch (e) {
      AppErrorHandler.showErrorSnackBar(context, e);
    } finally {
      setState(() => _isLoading = false);
    }
  }
 
  Future<void> _signInWithGoogle() async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    
    if (!_tocAccepted) {
      messenger.showSnackBar(const SnackBar(content: Text('Please accept Terms & Conditions')));
      return;
    }
 
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
 
    try {
      final success = await auth.signInWithGoogle();
      if (!mounted) return;
      if (success) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        messenger.showSnackBar(SnackBar(content: Text(auth.errorMessage ?? 'Google sign-in cancelled')));
      }
    } catch (e) {
      AppErrorHandler.showErrorSnackBar(context, e);
    } finally {
      setState(() => _isLoading = false);
    }
  }
 
  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }
 
  int _getPasswordStrength(String password) {
    int score = 0;
    if (password.length >= 8) score++;
    if (password.contains(RegExp(r'[A-Z]'))) score++;
    if (password.contains(RegExp(r'[0-9]'))) score++;
    if (password.contains(RegExp(r'[!@#$%^&*]'))) score++;
    return score.clamp(0, 4);
  }
 
  Color _passwordStrengthColor(int strength) => switch (strength) {
        0 => Colors.red,
        1 => Colors.orange,
        2 => Colors.yellow,
        3 => Colors.lightGreen,
        4 => Colors.green,
        _ => Colors.red,
      };
 
  String _passwordStrengthText(int strength) => switch (strength) {
        0 => 'Too weak',
        1 => 'Weak',
        2 => 'Fair',
        3 => 'Good',
        4 => 'Strong',
        _ => 'Too weak',
      };
 
  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 32),
                      const Center(child: VapeShopLogoImage()),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: _displayNameController,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty 
                            ? 'Please enter your full name' 
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if ((value ?? '').trim().isEmpty) return 'Enter email';
                          if (!_isValidEmail(value!.trim())) return 'Invalid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword 
                                ? Icons.visibility 
                                : Icons.visibility_off),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                          border: const OutlineInputBorder(),
                        ),
                        validator: Validators.validatePassword,
                      ),
                      Container(
                        margin: const EdgeInsets.only(top: 8, left: 16, right: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Password Strength', 
                                style: TextStyle(color: Colors.white70)),
                            LinearProgressIndicator(
                              value: _getPasswordStrength(_passwordController.text) / 4.0,
                              backgroundColor: Colors.white24,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _passwordStrengthColor(_getPasswordStrength(_passwordController.text)),
                              ),
                            ),
                            Text(
                              _passwordStrengthText(_getPasswordStrength(_passwordController.text)),
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _obscureConfirmPassword,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          prefixIcon: const Icon(Icons.lock_outlined),
                          suffixIcon: IconButton(
                            icon: Icon(_obscureConfirmPassword 
                                ? Icons.visibility 
                                : Icons.visibility_off),
                            onPressed: () => setState(() => 
                                _obscureConfirmPassword = !_obscureConfirmPassword),
                          ),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if ((value ?? '').isEmpty) return 'Please confirm password';
                          if (value != _passwordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number (optional)',
                          prefixIcon: Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: Validators.validatePHPhone,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _register,
                          child: _isLoading 
                              ? const CircularProgressIndicator()
                              : const Text('Create Account'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SocialSignInButtons(onGooglePressed: _signInWithGoogle),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Already have account? Sign In'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: TocCheckbox(
                value: _tocAccepted,
                onChanged: (value) => setState(() => _tocAccepted = value ?? false),
                message: 'By registering you agree to our',
                onTocTap: () {},
              ),
            ),
          ],
        ),
      ),
    );
  }
}