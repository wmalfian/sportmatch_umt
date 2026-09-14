// File: lib/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart'; 
import 'login_screen.dart';
import 'edit_profile_screen.dart';
import 'fancy_route.dart'; 
import 'main.dart'; 

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? "";

  @override
  Widget build(BuildContext context) {
    if (_currentUserId.isEmpty) return const Scaffold(body: Center(child: Text("Please login first")));

    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    final Color textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(_currentUserId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || !snapshot.data!.exists) return const Center(child: Text("User data not found"));

          var userData = snapshot.data!.data() as Map<String, dynamic>;
          String name = userData['name'] ?? "Student";
          String email = userData['email'] ?? "";
          String phone = userData['phone'] ?? "No phone set";
          String bio = userData['bio'] ?? "UMT Student"; // We moved this UP
          String photoUrl = userData['photoUrl'] ?? "";

          return SingleChildScrollView(
            child: Column(
              children: [
                // 1. VISUAL: CURVED GRADIENT HEADER
                Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none, 
                  children: [
                    Container(
                      height: 220,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color(0xFF00509D), Color(0xFF003060)], 
                        ),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
                      ),
                    ),
                    const Positioned(
                      top: 60,
                      child: Text("My Profile", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                    
                    // --- PROFILE CARD (CLICKABLE) ---
                    Positioned(
                      bottom: -60,
                      child: Container(
                        width: MediaQuery.of(context).size.width * 0.85,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                             BoxShadow(
                               color: Colors.black.withValues(alpha: isDarkMode ? 0.3 : 0.08), 
                               blurRadius: 20, 
                               offset: const Offset(0, 10)
                             )
                          ],
                        ),
                        child: Material(
                          color: cardColor, 
                          borderRadius: BorderRadius.circular(25),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(25),
                            onTap: () {
                              Navigator.push(
                                context, 
                                FancyRoute(page: EditProfileScreen(
                                  currentName: name, 
                                  currentPhone: phone, 
                                  currentBio: bio, 
                                  currentPhotoUrl: photoUrl,
                                  currentEmail: email,
                                ))
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  // Profile Picture
                                  Container(
                                    width: 70, height: 70,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: const Color(0xFF00509D), width: 3),
                                      color: Colors.grey[200],
                                      image: photoUrl.isNotEmpty 
                                        ? DecorationImage(image: NetworkImage(photoUrl), fit: BoxFit.cover)
                                        : null,
                                    ),
                                    child: photoUrl.isEmpty ? const Icon(Icons.person, size: 40, color: Colors.grey) : null,
                                  ),
                                  const SizedBox(width: 20),
                                  
                                  // Text Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF00509D))), 
                                        const SizedBox(height: 4),
                                        
                                        // --- CHANGED: REPLACED MATRIC WITH BIO ---
                                        Text(
                                          bio, 
                                          maxLines: 1, 
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textColor)
                                        ),
                                        
                                        Text(email, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  
                                  const Icon(Icons.edit_outlined, color: Color(0xFF00C9A7)), 
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 80), 
                
                // 2. MENU OPTIONS
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25),
                  child: Column(
                    children: [
                       _buildInfoTile(context, Icons.phone, "Phone", phone),
                       const SizedBox(height: 15),
                       
                       // --- REMOVED BIO TILE FROM HERE (Since it's now in the card) ---

                       // --- DARK MODE SWITCH ---
                       Container(
                         padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                         decoration: BoxDecoration(
                           color: cardColor,
                           borderRadius: BorderRadius.circular(20),
                           boxShadow: [
                             BoxShadow(
                               color: Colors.black.withValues(alpha: isDarkMode ? 0.2 : 0.05), 
                               blurRadius: 10, offset: const Offset(0, 5)
                             )
                           ],
                         ),
                         child: SwitchListTile(
                           title: Text("Dark Mode", style: TextStyle(fontWeight: FontWeight.bold, color: textColor)),
                           secondary: Icon(Icons.dark_mode, color: const Color(0xFF00509D)),
                           activeThumbColor: const Color(0xFF00C9A7),
                           value: SportMatchApp.themeNotifier.value == ThemeMode.dark,
                           onChanged: (bool isDark) {
                             SportMatchApp.themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
                           },
                         ),
                       ),
                       // ------------------------

                       const SizedBox(height: 15),
                       
                       // LOGOUT BUTTON
                       GestureDetector(
                         onTap: () {
                           showDialog(
                             context: context,
                             builder: (context) => AlertDialog(
                               title: const Text("Log Out"),
                               content: const Text("Are you sure you want to log out?"),
                               actions: [
                                 TextButton(
                                   onPressed: () => Navigator.pop(context), 
                                   child: const Text("Cancel"),
                                 ),
                                 ElevatedButton(
                                   style: ElevatedButton.styleFrom(
                                     backgroundColor: Colors.red,
                                     foregroundColor: Colors.white,
                                   ),
                                   onPressed: () async {
                                     Navigator.pop(context); 
                                     await AuthService().signOut();
                                     if (context.mounted) {
                                       Navigator.of(context).pushAndRemoveUntil(
                                         MaterialPageRoute(builder: (context) => const LoginScreen()), 
                                         (route) => false
                                       );
                                     }
                                   }, 
                                   child: const Text("Log Out"),
                                 )
                               ],
                             )
                           );
                         },
                         child: _buildMenuTile(context, Icons.logout, "Log out", isDestructive: true),
                       ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        }
      ),
    );
  }

  Widget _buildInfoTile(BuildContext context, IconData icon, String label, String value) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    Color textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.2 : 0.02), 
            blurRadius: 10, offset: const Offset(0, 5)
          )
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF00509D)),
          const SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: textColor)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildMenuTile(BuildContext context, IconData icon, String title, {bool isDestructive = false}) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    Color textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
           BoxShadow(
             color: Colors.black.withValues(alpha: isDarkMode ? 0.2 : 0.02), 
             blurRadius: 10, offset: const Offset(0, 5)
           )
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDestructive ? const Color(0xFFFFEBEE) : const Color(0xFFE3F2FD), 
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: isDestructive ? Colors.red : const Color(0xFF00509D), size: 22),
        ),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16, color: textColor)),
        trailing: const Icon(Icons.chevron_right, size: 24, color: Colors.grey),
      ),
    );
  }
}
