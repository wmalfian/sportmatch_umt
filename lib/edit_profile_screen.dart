// File: lib/edit_profile_screen.dart
import 'dart:io'; 
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart'; 
import 'package:firebase_storage/firebase_storage.dart'; 

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentPhone;
  final String currentBio;
  final String currentPhotoUrl; 
  final String currentEmail; // <--- NEW PARAMETER

  const EditProfileScreen({
    super.key, 
    required this.currentName, 
    required this.currentPhone, 
    required this.currentBio,
    required this.currentPhotoUrl,
    required this.currentEmail, // <--- REQURIED
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _bioController;
  late TextEditingController _emailController; // <--- NEW CONTROLLER
  
  File? _imageFile; 
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _phoneController = TextEditingController(text: widget.currentPhone);
    _bioController = TextEditingController(text: widget.currentBio);
    _emailController = TextEditingController(text: widget.currentEmail); // <--- INIT
  }

  // 1. FUNCTION: Pick Image from Gallery
  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  // 2. FUNCTION: Upload Image to Firebase Storage & Get URL
  Future<String?> _uploadImage(String userId) async {
    if (_imageFile == null) return null;

    try {
      final storageRef = FirebaseStorage.instance.ref().child('profiles/$userId.jpg');
      await storageRef.putFile(_imageFile!);
      return await storageRef.getDownloadURL();
    } catch (e) {
      debugPrint("Error uploading image: $e");
      return null;
    }
  }

  // 3. FUNCTION: Save Everything
  Future<void> _saveProfile() async {
    setState(() => _isLoading = true);
    
    User? currentUser = FirebaseAuth.instance.currentUser;
    String userId = currentUser?.uid ?? "";

    if (userId.isNotEmpty) {
      try {
        String photoUrl = widget.currentPhotoUrl;

        // A. Upload Image if new one picked
        if (_imageFile != null) {
          String? newUrl = await _uploadImage(userId);
          if (newUrl != null) photoUrl = newUrl;
        }

        // B. Update Email (Sensitive Action)
        String newEmail = _emailController.text.trim();
        if (newEmail != widget.currentEmail && newEmail.isNotEmpty) {
          try {
            // This tries to update the Login Email
            await currentUser?.verifyBeforeUpdateEmail(newEmail);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Verification email sent to new address!")));
          } catch (e) {
            // If user hasn't logged in recently, this might fail
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("To change email, please logout and login again first."), backgroundColor: Colors.red));
            setState(() => _isLoading = false);
            return; // Stop saving if email failed
          }
        }

        // C. Update Firestore Database (The Profile Display)
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'bio': _bioController.text.trim(),
          'email': newEmail, // Update display email
          'photoUrl': photoUrl, 
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile Updated!")));
          Navigator.pop(context); 
        }
      } catch (e) {
        if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
        }
      }
    }
    
    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    ImageProvider? imageProvider;
    if (_imageFile != null) {
      imageProvider = FileImage(_imageFile!); 
    } else if (widget.currentPhotoUrl.isNotEmpty) {
      imageProvider = NetworkImage(widget.currentPhotoUrl); 
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Profile", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF00509D), 
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), 
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 60, 
                    backgroundColor: const Color(0xFFE3F2FD), 
                    backgroundImage: imageProvider, 
                    child: imageProvider == null 
                        ? const Icon(Icons.person, size: 60, color: Color(0xFF00509D)) 
                        : null,
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: GestureDetector(
                      onTap: _pickImage, 
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFF00509D),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                      ),
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(height: 30),
            
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: "Userame", border: OutlineInputBorder())),
            const SizedBox(height: 20),
            // --- NEW EMAIL FIELD ---
            TextField(controller: _emailController, decoration: const InputDecoration(labelText: "Email Address", border: OutlineInputBorder())),
            const SizedBox(height: 20),
            TextField(controller: _phoneController, decoration: const InputDecoration(labelText: "Phone Number", border: OutlineInputBorder())),
            const SizedBox(height: 20),
            TextField(controller: _bioController, decoration: const InputDecoration(labelText: "Bio", border: OutlineInputBorder())),
            const SizedBox(height: 40),
            
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveProfile,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00509D), foregroundColor: Colors.white),
                child: _isLoading 
                    ? const CircularProgressIndicator(color: Colors.white) 
                    : const Text("Save Changes"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
