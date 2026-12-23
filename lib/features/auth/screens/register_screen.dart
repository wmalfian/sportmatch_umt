// File: lib/features/auth/screens/register_screen.dart
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/features/auth/services/auth_service.dart';
import 'package:sportmatch_umt/app/main_layout.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/config/app_config.dart';
import 'package:sportmatch_umt/core/utils/app_snackbar.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_dropdown.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String _selectedGender = '';

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _handleRegister() async {
    final name = _nameController.text.trim();
    final rawPhone = _phoneController.text.trim();
    final digitsOnly = rawPhone.replaceAll(RegExp(r'\D'), '');
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmController.text.trim();

    if (name.isEmpty || rawPhone.isEmpty || email.isEmpty) {
      AppSnackBar.warning(context, 'Please fill in all fields');
      return;
    }
    if (digitsOnly.length < 8 || digitsOnly.length > 12) {
      AppSnackBar.warning(context, 'Please enter a valid Malaysian phone number');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      AppSnackBar.warning(context, 'Please enter a valid email address');
      return;
    }
    if (password.length < 6) {
      AppSnackBar.warning(context, 'Password must be at least 6 characters');
      return;
    }
    if (password != confirmPassword) {
      AppSnackBar.error(context, 'Passwords do not match');
      return;
    }
    if (_selectedGender.isEmpty) {
      AppSnackBar.warning(context, 'Please select your gender');
      return;
    }

    setState(() => _isLoading = true);

    String cleanPhone = digitsOnly;
    if (cleanPhone.startsWith('60') && cleanPhone.length > 9) {
      cleanPhone = cleanPhone.substring(2);
    }
    if (cleanPhone.startsWith('0')) cleanPhone = cleanPhone.substring(1);
    final String fullPhone = '${AppConfig.defaultCountryDialCode}$cleanPhone';

    final authService = AuthService();
    final String? error = await authService.signUp(
      email: email,
      password: password,
      name: name,
      phone: fullPhone,
      gender: _selectedGender,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainLayout()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppTheme.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      body: LiquidGlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiquidGlassCard(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(10),
                  onTap: () => Navigator.pop(context),
                  child: const Icon(Icons.arrow_back_rounded, size: 22),
                ),
                const SizedBox(height: 20),
                Text(
                  'Create Account',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Join the SportMatch community.',
                  style: TextStyle(fontSize: 15, color: subColor),
                ),
                const SizedBox(height: 22),
                LiquidGlassCard(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_android_rounded),
                          prefixText: '${AppConfig.defaultCountryDialCode} ',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _confirmController,
                        obscureText: _obscureConfirm,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          prefixIcon: const Icon(Icons.lock_clock_outlined),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                            ),
                            onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LiquidGlassDropdown<String?>(
                        value:
                            _selectedGender.isEmpty ? null : _selectedGender,
                        labelText: 'Gender (Required)',
                        hintText: 'Choose your gender',
                        prefixIcon: Icons.wc_rounded,
                        options: const [
                          LiquidGlassDropdownOption(
                            value: 'Male',
                            label: 'Male',
                            icon: Icons.male_rounded,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Female',
                            label: 'Female',
                            icon: Icons.female_rounded,
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedGender = val);
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      LiquidGlassButton(
                        label: 'Sign Up',
                        isLoading: _isLoading,
                        onPressed: _handleRegister,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
