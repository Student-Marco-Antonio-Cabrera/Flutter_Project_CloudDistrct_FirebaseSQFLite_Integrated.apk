import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_footer.dart';
import 'login_screen.dart';
import 'home_screen.dart';
 
class AgeVerificationScreen extends StatefulWidget {
  static const String routeName = '/age-verification';
  const AgeVerificationScreen({super.key});
 
  @override
  State<AgeVerificationScreen> createState() => _AgeVerificationScreenState();
}
 
class _AgeVerificationScreenState extends State<AgeVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  DateTime? _birthDate;
  String? _selectedRegion;
  bool _tosAccepted = false;
  bool _isSubmitting = false;
  final regions = ['US (21+)', 'Other (18+)'];
 
  late TextEditingController _birthDateController;
 
  // Brand colors — consistent throughout the screen
  static const _purple      = Color(0xFF6B21A8);
  static const _purpleDark  = Color(0xFF4A1272);
  static const _fieldFill   = Color(0x33FFFFFF); // white 20%
  static const _borderColor = Color(0x55FFFFFF); // white 33%
  static const _dropdownBg  = Color(0xFF3B1069); // deep purple for dropdown popup
 
  @override
  void initState() {
    super.initState();
    _birthDateController = TextEditingController();
  }
 
  @override
  void dispose() {
    _birthDateController.dispose();
    super.dispose();
  }
 
  // ── Helpers ──────────────────────────────────────────────────────────────
 
  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70),
      prefixIcon: Icon(icon, color: Colors.white60, size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.white, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      errorStyle: const TextStyle(color: Colors.redAccent),
    );
  }
 
  // ── Logic ─────────────────────────────────────────────────────────────────
 
  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.subtract(const Duration(days: 365 * 25)),
      firstDate: DateTime(1920),
      lastDate: now.subtract(const Duration(days: 365 * 18)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: _purple,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _birthDate = picked;
        _birthDateController.text = DateFormat('MMM dd, yyyy').format(picked);
      });
    }
  }
 
  int _calculateAge(DateTime birthDate) {
    final now = DateTime.now();
    var age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age;
  }
 
  int get _minAge =>
      (_selectedRegion == 'US (21+)' || _selectedRegion == null) ? 21 : 18;
 
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select your date of birth')),
      );
      return;
    }
    final age = _calculateAge(_birthDate!);
    if (age < _minAge) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You must be $_minAge or older to continue')),
      );
      return;
    }
    if (!_tosAccepted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please accept the Terms of Service')),
      );
      return;
    }
 
    final authProvider = context.read<AuthProvider>();
 
    setState(() => _isSubmitting = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ageVerified', true);
    await prefs.setString(
        'ageVerifiedAt', DateFormat('yyyy-MM-dd').format(DateTime.now()));
    await prefs.setInt('birthYear', _birthDate!.year);
    await prefs.setString(
      'regionCode',
      (_selectedRegion == 'US (21+)' || _selectedRegion == null)
          ? 'US'
          : 'INTL',
    );
 
    if (!mounted) return;
 
    if (authProvider.isLoggedIn) {
      Navigator.pushReplacementNamed(context, HomeScreen.routeName);
    } else {
      Navigator.pushReplacementNamed(context, LoginScreen.routeName);
    }
  }
 
  // ── Build ─────────────────────────────────────────────────────────────────
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: SizedBox.expand(
        child: Container(
          decoration: AppTheme.gradientFor(context),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
 
                  // ── Icon + heading ───────────────────────────────────────
                  Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.12),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3), width: 1.5),
                    ),
                    child: const Icon(Icons.verified_user_outlined,
                        size: 48, color: Colors.white),
                  ),
                  const SizedBox(height: 24),
 
                  Text(
                    'Age Verification',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Vape products are age-restricted.\nPlease confirm you are of legal age to proceed.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Colors.white60, height: 1.5),
                  ),
 
                  const SizedBox(height: 36),
 
                  // ── Date of Birth ────────────────────────────────────────
                  TextFormField(
                    controller: _birthDateController,
                    readOnly: true,
                    onTap: _pickBirthDate,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: _fieldDecoration(
                      label: 'Date of Birth',
                      icon: Icons.cake_outlined,
                      suffixIcon: const Icon(Icons.calendar_today_outlined,
                          color: Colors.white54, size: 18),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Please select your birth date' : null,
                  ),
 
                  const SizedBox(height: 16),
 
                  // ── Region ───────────────────────────────────────────────
                  DropdownButtonFormField<String>(
                    initialValue: regions.contains(_selectedRegion)
                        ? _selectedRegion
                        : null,
                    hint: const Text('Select your region',
                        style: TextStyle(color: Colors.white54, fontSize: 14)),
                    // ✅ KEY FIX: dark background so items are visible
                    dropdownColor: _dropdownBg,
                    decoration: _fieldDecoration(
                      label: 'Region',
                      icon: Icons.public_outlined,
                    ),
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    iconEnabledColor: Colors.white60,
                    items: regions
                        .map((r) => DropdownMenuItem(
                              value: r,
                              child: Text(r,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 15)),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedRegion = v),
                    validator: (v) =>
                        v == null ? 'Please select your region' : null,
                  ),
 
                  const SizedBox(height: 24),
 
                  // ── Terms checkbox ───────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _fieldFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: _tosAccepted,
                            onChanged: (v) =>
                                setState(() => _tosAccepted = v ?? false),
                            activeColor: _purple,
                            checkColor: Colors.white,
                            side: const BorderSide(
                                color: Colors.white54, width: 1.5),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () =>
                                Navigator.pushNamed(context, '/toc'),
                            child: RichText(
                              text: TextSpan(
                                style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    height: 1.4),
                                children: [
                                  TextSpan(
                                    text: 'I confirm I am $_minAge+ years old and agree to the ',
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 13),
                                  ),
                                  const TextSpan(
                                    text: 'Terms of Service & Privacy Policy',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      decoration: TextDecoration.underline,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const TextSpan(text: '.'),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
 
                  const SizedBox(height: 32),
 
                  // ── Submit button ────────────────────────────────────────
                  SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _purple,
                        disabledBackgroundColor: _purpleDark,
                        elevation: 4,
                        shadowColor: _purple.withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.verified_outlined,
                                    color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Verify Age & Continue',
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.3),
                                ),
                              ],
                            ),
                    ),
                  ),
 
                  const SizedBox(height: 12),
 
                  // ── Exit ─────────────────────────────────────────────────
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Exit',
                      style: TextStyle(
                          color: Colors.white54,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
 
                  AppFooter.pleaseWait(),
                  const SizedBox(height: 16),
                ],
              ),       // Column
            ),         // Form
          ),           // SingleChildScrollView
        ),             // SafeArea
      ),               // Container
    ),                 // SizedBox.expand
    );                 // Scaffold
  }
}
 