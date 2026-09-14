// File: lib/user_profile_view.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfileView extends StatelessWidget {
  final String userId;

  const UserProfileView({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    final Color textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(userId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("User not found"));
          }

          var userData = snapshot.data!.data() as Map<String, dynamic>;
          String name = userData['name'] ?? "Student";
          String email = userData['email'] ?? "No Email";
          String phone = userData['phone'] ?? "No phone set";
          String bio = userData['bio'] ?? "UMT Student";
          String photoUrl = userData['photoUrl'] ?? "";

          return SingleChildScrollView(
            child: Column(
              children: [
                // 1. HEADER WITH BACK BUTTON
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
                    // Back Button
                    Positioned(
                      top: 50,
                      left: 20,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const Positioned(
                      top: 60,
                      child: Text("Player Profile", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                    
                    // 2. PROFILE CARD
                    Positioned(
                      bottom: -60,
                      child: Container(
                        width: MediaQuery.of(context).size.width * 0.85,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                             BoxShadow(
                               color: Colors.black.withValues(alpha: isDarkMode ? 0.3 : 0.08), 
                               blurRadius: 20, 
                               offset: const Offset(0, 10)
                             )
                          ],
                        ),
                        child: Row(
                          children: [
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
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF00509D))), 
                                  const SizedBox(height: 4),
                                  Text(bio, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textColor)),
                                  Text(email, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 90),

                // 3. READ-ONLY INFO TILES
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25),
                  child: Column(
                    children: [
                      _buildInfoTile(context, Icons.phone, "Phone Number", phone),
                      const SizedBox(height: 15),
                      _buildInfoTile(context, Icons.info_outline, "About", bio),
                    ],
                  ),
                ),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: textColor)),
              ],
            ),
          )
        ],
      ),
    );
  }
}
