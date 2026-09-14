// File: lib/register_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';     
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'auth_service.dart';      
import 'main_layout.dart';   

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Controllers
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  
  bool _isLoading = false;

  void _handleRegister() async {
    // 1. Input Validation
    if (_nameController.text.trim().isEmpty || _phoneController.text.trim().isEmpty) {
       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please fill in all fields"), backgroundColor: Colors.orange));
       return;
    }
    if (_passwordController.text != _confirmController.text) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Passwords do not match"), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);

    // 2. Create Auth User
    final authService = AuthService();
    String? error = await authService.signUp(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
    );

    // 3. If Successful, Save Details to Firestore
    if (error == null) {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        try {
          // Combine Country Code (+60) with the user input for storage
          // Remove leading '0' if user typed it (e.g. 012 -> +6012)
          String cleanPhone = _phoneController.text.trim();
          if (cleanPhone.startsWith('0')) cleanPhone = cleanPhone.substring(1);
          String fullPhone = "+60$cleanPhone";

          await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
            'name': _nameController.text.trim(), // Saved as "Username"
            'phone': fullPhone,                  // Saved with +60
            'email': _emailController.text.trim(),
            'matric': '', 
            'bio': 'no bio',
            'photoUrl': '', 
            'createdAt': FieldValue.serverTimestamp(),
          });

          if (mounted) {
            // Navigate to Home
            Navigator.pushReplacement(
              context, 
              MaterialPageRoute(builder: (context) => const MainLayout())
            );
          }
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Database Error: $e"), backgroundColor: Colors.red));
        }
      }
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error), backgroundColor: Colors.red));
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // --- 1. HEADER ---
            Container(
              height: 260,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFF00509D), Color(0xFF003060)], 
                ),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(50)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 30),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text("Create\nAccount", style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.white, height: 1.1)),
                  ],
                ),
              ),
            ),

            // --- 2. FORM ---
            Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                children: [
                  // 1. USERNAME
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: "Username", // Changed from "Full Name"
                      labelStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.person, color: Color(0xFF00509D)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. PHONE NUMBER (With Country Code)
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: "Phone Number",
                      labelStyle: TextStyle(color: Colors.grey[600]),
                      // Icon + Country Code Prefix
                      prefixIcon: const Icon(Icons.phone_android, color: Color(0xFF00509D)),
                      prefixText: '+60 ', // Visual Prefix
                      prefixStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 3. EMAIL
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: "Email", // Changed from "Student Email"
                      labelStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF00509D)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // 4. PASSWORD
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: "Password",
                      labelStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF00509D)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // 5. CONFIRM PASSWORD
                  TextField(
                    controller: _confirmController,
                    obscureText: true,
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: "Confirm Password",
                      labelStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.lock_clock, color: Color(0xFF00509D)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                      filled: true, fillColor: Colors.grey.shade50,
                    ),
                  ),
                  
                  const SizedBox(height: 30),
                  
                  // SIGN UP BUTTON
                  Container(
                    width: double.infinity,
                    height: 55,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF00509D), Color(0xFF0075E1)]),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [BoxShadow(color: const Color(0xFF00509D).withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 5))],
                    ),
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleRegister,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent, 
                        shadowColor: Colors.transparent, 
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
                      ),
                      child: _isLoading 
                        ? const CircularProgressIndicator(color: Colors.white) 
                        : const Text("Sign Up", style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
