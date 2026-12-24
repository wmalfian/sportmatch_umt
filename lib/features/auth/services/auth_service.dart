// File: lib/features/auth/services/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sportmatch_umt/core/services/push_notification_service.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static bool _googleInitialized = false;

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleInitialized = true;
  }

  // 1. SIGN UP (Register)
  Future<String?> signUp({
    required String email,
    required String password,
    String name = 'Player',
    String phone = '',
    required String gender,
  }) async {
    try {
      final UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final User? user = result.user;

      if (user != null) {
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'email': email,
          'name': name.isEmpty ? 'Player' : name,
          'phone': phone,
          'gender': gender,
          'bio': 'Ready to play!',
          'photoUrl': '',
          'createdAt': FieldValue.serverTimestamp(),
        });

        try {
          await user.sendEmailVerification();
        } catch (e) {
          debugPrint('Email verification send skipped: $e');
        }
      }
      return null; // Null means Success
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Authentication failed.';
    } catch (_) {
      return 'An unknown error occurred.';
    }
  }

  // 2. SIGN IN (Login)
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return null; // Success
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Sign in failed.';
    } catch (_) {
      return 'An unknown error occurred.';
    }
  }

  // 3. GOOGLE SIGN IN
  Future<String?> signInWithGoogle() async {
    try {
      await _ensureGoogleInitialized();
      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate();

      final String? idToken = account.authentication.idToken;
      if (idToken == null) {
        return 'Google Sign-In did not return an ID token. Check Firebase SHA-1 setup.';
      }

      String? accessToken;
      try {
        final authz = await account.authorizationClient
            .authorizationForScopes(const ['email']);
        accessToken = authz?.accessToken;
      } catch (_) {}

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: accessToken,
      );

      final UserCredential result =
          await _auth.signInWithCredential(credential);
      final User? user = result.user;

      if (user != null) {
        final userRef = _firestore.collection('users').doc(user.uid);
        final doc = await userRef.get();
        if (!doc.exists) {
          await userRef.set({
            'uid': user.uid,
            'email': user.email ?? account.email,
            'name': (user.displayName?.isNotEmpty == true)
                ? user.displayName
                : (account.displayName ?? 'Player'),
            'phone': '',
            'gender': '',
            'bio': 'Ready to play!',
            'photoUrl': user.photoURL ?? account.photoUrl ?? '',
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return 'Google Sign-In cancelled.';
      }
      return e.description ??
          'Google Sign-In failed (${e.code.name}). Check Firebase SHA-1 setup.';
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Google Sign-In failed.';
    } catch (e) {
      debugPrint('Google Sign-In error: $e');
      return 'Could not complete Google Sign-In.';
    }
  }

  /// Returns the current user's saved gender (`'Male'` / `'Female'`), or `''` if not set.
  Future<String> getCurrentUserGender() async {
    final user = _auth.currentUser;
    if (user == null) return '';
    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (!doc.exists) return '';
      return (doc.data()?['gender'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  // 4. PASSWORD RESET
  Future<String?> sendPasswordResetEmail({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Could not send reset email.';
    } catch (_) {
      return 'An unknown error occurred.';
    }
  }

  // 5. EMAIL VERIFICATION
  Future<String?> resendEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return 'Not signed in.';
      await user.sendEmailVerification();
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Could not send verification email.';
    } catch (_) {
      return 'An unknown error occurred.';
    }
  }

  // 5b. CHANGE PASSWORD
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _auth.currentUser;
      final email = user?.email;
      if (user == null || email == null || email.isEmpty) {
        return 'Not signed in with an email/password account.';
      }
      final cred = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Could not update password.';
    } catch (_) {
      return 'An unknown error occurred.';
    }
  }

  // 6. DELETE ACCOUNT (Play Store / App Store Compliance)
  Future<String?> deleteAccount() async {
    try {
      var user = _auth.currentUser;
      if (user == null) return 'Not signed in.';

      try {
        await user.reload();
        user = _auth.currentUser;
      } catch (_) {}
      if (user == null) return 'Not signed in.';

      final lastSignIn = user.metadata.lastSignInTime;
      if (lastSignIn != null &&
          DateTime.now().difference(lastSignIn).inMinutes >= 4) {
        return 'For security, please log out and log back in before deleting your account.';
      }

      final String uid = user.uid;

      // Clean up hosted matches, joined matches, and waitlist entries.
      try {
        final joinedMatches = await _firestore
            .collection('matches')
            .where('joinedUserIds', arrayContains: uid)
            .get();
        for (final doc in joinedMatches.docs) {
          final data = doc.data();
          if (data['hostId'] == uid) {
            while (true) {
              final messagesSnap = await doc.reference
                  .collection('messages')
                  .limit(450)
                  .get();
              if (messagesSnap.docs.isEmpty) break;
              final batch = _firestore.batch();
              for (final msgDoc in messagesSnap.docs) {
                batch.delete(msgDoc.reference);
              }
              await batch.commit();
            }
            await doc.reference.delete();
            continue;
          }
          await doc.reference.update({
            'joinedUserIds': FieldValue.arrayRemove([uid]),
            'currentPlayers': FieldValue.increment(-1),
            'waitlistUserIds': FieldValue.arrayRemove([uid]),
          });
        }

        final waitlisted = await _firestore
            .collection('matches')
            .where('waitlistUserIds', arrayContains: uid)
            .get();
        for (final doc in waitlisted.docs) {
          await doc.reference.update({
            'waitlistUserIds': FieldValue.arrayRemove([uid]),
          });
        }
      } catch (e) {
        debugPrint('Match cleanup during account deletion warning: $e');
      }

      await ReminderService.cancelAllReminders();
      await _firestore.collection('users').doc(uid).delete();
      await user.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return 'For security, please log out and log back in before deleting your account.';
      }
      return e.message ?? 'Could not delete account.';
    } catch (_) {
      return 'An unknown error occurred.';
    }
  }

  // 7. SIGN OUT
  Future<void> signOut() async {
    await PushNotificationService.clearTokenForCurrentUser();
    await ReminderService.cancelAllReminders();
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
    await _auth.signOut();
  }
}
