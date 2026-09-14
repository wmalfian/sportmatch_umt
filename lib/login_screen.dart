// File: lib/login_screen.dart
import 'package:flutter/material.dart';
import 'register_screen.dart';
import 'main_layout.dart'; 
import 'forgot_password_screen.dart';
import 'auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  
  bool _isLoading = false;
  bool _isPasswordVisible = false; // 1. Added State Variable

  void _handleLogin() async {
    setState(() => _isLoading = true);
    final authService = AuthService();
    String? error = await authService.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
    );
    setState(() => _isLoading = false);

    if (error == null) {
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const MainLayout()));
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, 
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 1. VISUAL: CURVED GRADIENT HEADER
            Container(
              height: 320,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFF00509D), Color(0xFF002040)], 
                ),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(50)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 40),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(15)),
                      child: const Icon(Icons.sports_handball, size: 50, color: Colors.white),
                    ),
                    const SizedBox(height: 20),
                    const Text("Welcome\nBack!", style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white, height: 1.1)),
                    const SizedBox(height: 10),
                    Text("Sign in to find your match.", style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 16)),
                  ],
                ),
              ),
            ),

            // 2. FORM
            Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                children: [
                  TextField(
                    controller: _emailController,
                    style: const TextStyle(color: Colors.black), 
                    decoration: InputDecoration(
                      labelText: "Student Email",
                      labelStyle: TextStyle(color: Colors.grey[600]), 
                      prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF00509D)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.grey.shade200)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // --- PASSWORD FIELD WITH TOGGLE ---
                  TextField(
                    controller: _passwordController,
                    obscureText: !_isPasswordVisible, // Toggles based on state
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: "Password",
                      labelStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF00509D)),
                      
                      // Eye Icon Button
                      suffixIcon: IconButton(
                        icon: Icon(
                          _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                          color: Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            _isPasswordVisible = !_isPasswordVisible;
                          });
                        },
                      ),
                      
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.grey.shade200)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  // ----------------------------------
                  
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ForgotPasswordScreen())),
                      child: const Text("Forgot Password?", style: TextStyle(color: Colors.grey)),
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // 3. GRADIENT BUTTON
                  Container(
                    width: double.infinity,
                    height: 55,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF00509D), Color(0xFF0075E1)]), 
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [BoxShadow(color: const Color(0xFF00509D).withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 5))],
                    ),
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                      child: _isLoading 
                        ? const CircularProgressIndicator(color: Colors.white) 
                        : const Text("Login", style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  
                  const SizedBox(height: 30),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("New here? ", style: TextStyle(color: Colors.black)), 
                      GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const RegisterScreen())),
                        child: const Text("Create Account", style: TextStyle(color: Color(0xFF00509D), fontWeight: FontWeight.bold)),
                      )
                    ],
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
