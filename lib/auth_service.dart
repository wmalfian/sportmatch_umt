// File: lib/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 1. SIGN UP (Register)
  Future<String?> signUp({required String email, required String password}) async {
    try {
      // Create User in Firebase Auth
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email, 
        password: password
      );
      
      User? user = result.user;

      // Create User Document in Firestore
      if (user != null) {
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'email': email,
          'name': 'Student', // Default name
          'createdAt': FieldValue.serverTimestamp(),
          'photoUrl': '',
          'phone': '',
          'matric': '',
          'bio': 'UMT Student',
        });
      }
      return null; // Null means Success
    } on FirebaseAuthException catch (e) {
      return e.message; // Return error message
    } catch (e) {
      return "An unknown error occurred.";
    }
  }

  // 2. SIGN IN (Login)
  Future<String?> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return null; // Success
    } on FirebaseAuthException catch (e) {
      return e.message;
    } catch (e) {
      return "An unknown error occurred.";
    }
  }

  // 3. SIGN OUT
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
