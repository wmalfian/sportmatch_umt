// File: lib/forgot_password_screen.dart
import 'package:flutter/material.dart';

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Reset Password"), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(25.0),
        child: Column(
          children: [
            const Text("Enter your email to receive a reset link.", style: TextStyle(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 20),
            const TextField(decoration: InputDecoration(labelText: "Email", border: OutlineInputBorder())),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                   Navigator.pop(context);
                   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Reset link sent!")));
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00509D), foregroundColor: Colors.white),
                child: const Text("Send Reset Link"),
              ),
            )
          ],
        ),
      ),
    );
  }
}
