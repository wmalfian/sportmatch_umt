// File: lib/edit_profile_screen.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'theme/app_theme.dart';
import 'utils/sport_assets.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentPhone;
  final String currentBio;
  final String currentPhotoUrl;
  final String currentEmail;
  final String currentGender;
  final List<String> currentFavoriteSports;

  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentPhone,
    required this.currentBio,
    required this.currentPhotoUrl,
    required this.currentEmail,
    this.currentGender = '',
    this.currentFavoriteSports = const [],
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _bioController;
  late TextEditingController _emailController;
  late String _selectedGender;
  late List<String> _selectedFavoriteSports;

  File? _imageFile;
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _phoneController = TextEditingController(text: widget.currentPhone);
    _bioController = TextEditingController(text: widget.currentBio);
    _emailController = TextEditingController(text: widget.currentEmail);
    _selectedGender = widget.currentGender;
    _selectedFavoriteSports = List<String>.from(widget.currentFavoriteSports);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      // Keep avatar compact (~15-25 KB) so it fits cleanly inside Firestore.
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 65,
        maxWidth: 320,
        maxHeight: 320,
      );
      if (pickedFile != null && mounted) {
        setState(() => _imageFile = File(pickedFile.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not pick image: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<String?> _encodeImageAsDataUri() async {
    if (_imageFile == null) return null;
    try {
      final Uint8List bytes = await _imageFile!.readAsBytes();
      // Safety cap (300 KB) so Firestore 1 MB doc limit is never approached.
      if (bytes.length > 300 * 1024) {
        return null;
      }
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    } catch (e) {
      debugPrint('Error encoding avatar: $e');
      return null;
    }
  }

  Future<void> _saveProfile() async {
    final String trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Display name cannot be empty.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }
    if (_selectedGender.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your gender before saving.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final User? currentUser = FirebaseAuth.instance.currentUser;
    final String userId = currentUser?.uid ?? '';

    if (userId.isNotEmpty) {
      try {
        String photoUrl = widget.currentPhotoUrl;

        if (_imageFile != null) {
          final String? encoded = await _encodeImageAsDataUri();
          if (encoded != null) {
            photoUrl = encoded;
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Selected photo is too large (max 300 KB). Please choose a smaller photo.',
                  ),
                  backgroundColor: AppTheme.warning,
                ),
              );
              setState(() => _isLoading = false);
            }
            return;
          }
        }

        final String newEmail = _emailController.text.trim();
        bool emailChangeRequested = false;
        if (newEmail != widget.currentEmail && newEmail.isNotEmpty) {
          if (!newEmail.contains('@') || !newEmail.contains('.')) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please enter a valid email address.'),
                  backgroundColor: AppTheme.warning,
                ),
              );
              setState(() => _isLoading = false);
            }
            return;
          }
          try {
            await currentUser?.verifyBeforeUpdateEmail(newEmail);
            emailChangeRequested = true;
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Verification email sent! Your email will update once you click the link.',
                  ),
                ),
              );
            }
          } on FirebaseAuthException catch (e) {
            final String msg = e.code == 'requires-recent-login'
                ? 'To change email, please logout and login again first.'
                : (e.message ?? 'Could not update email.');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(msg),
                  backgroundColor: AppTheme.danger,
                ),
              );
              setState(() => _isLoading = false);
            }
            return;
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not update email right now.'),
                  backgroundColor: AppTheme.danger,
                ),
              );
              setState(() => _isLoading = false);
            }
            return;
          }
        }

        // Only store the verified Auth email in Firestore.
        final String syncedEmail =
            currentUser?.email ?? widget.currentEmail;

        // Lock gender once set so users cannot change it after initial selection.
        final String finalGender = widget.currentGender.isNotEmpty
            ? widget.currentGender
            : _selectedGender;

        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'name': trimmedName,
          'phone': _phoneController.text.trim(),
          'bio': _bioController.text.trim(),
          'email': syncedEmail,
          'photoUrl': photoUrl,
          'gender': finalGender,
          'favoriteSports': _selectedFavoriteSports,
        }, SetOptions(merge: true));

        if (mounted) {
          if (!emailChangeRequested) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile Updated!'),
                backgroundColor: AppTheme.accentDeep,
              ),
            );
          }
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: AppTheme.danger,
            ),
          );
        }
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    Widget avatarWidget;
    if (_imageFile != null) {
      avatarWidget = ClipOval(
        child: Image.file(
          _imageFile!,
          width: 116,
          height: 116,
          fit: BoxFit.cover,
        ),
      );
    } else {
      avatarWidget = UserAvatar(
        photoUrl: widget.currentPhotoUrl,
        size: 116,
        backgroundColor: const Color(0xFFE3F2FD),
        iconSize: 58,
        iconColor: AppTheme.primary,
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Edit Profile')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Center(
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppTheme.accentGradient,
                        ),
                        child: avatarWidget,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: AppTheme.brandGradient,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                LiquidGlassCard(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(20),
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
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_android_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _bioController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Bio',
                          prefixIcon: Icon(Icons.info_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (widget.currentGender.isNotEmpty)
                        TextFormField(
                          initialValue: widget.currentGender,
                          enabled: false,
                          decoration: const InputDecoration(
                            labelText: 'Gender (Locked)',
                            helperText: 'Gender cannot be changed once set.',
                            prefixIcon: Icon(Icons.wc_rounded),
                            suffixIcon: Icon(Icons.lock_outline_rounded),
                          ),
                        )
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _selectedGender.isEmpty
                              ? null
                              : _selectedGender,
                          decoration: const InputDecoration(
                            labelText: 'Gender (Required)',
                            helperText:
                                'Once saved, your gender cannot be changed.',
                            prefixIcon: Icon(Icons.wc_rounded),
                          ),
                          items: SportAssets.userGenders
                              .map(
                                (g) => DropdownMenuItem(
                                  value: g,
                                  child: Text(g),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedGender = val);
                            }
                          },
                        ),
                      const SizedBox(height: 18),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Favorite Sports (for "For You" feed)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary(context),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: SportAssets.sports.map((sport) {
                          final bool selected =
                              _selectedFavoriteSports.contains(sport);
                          return FilterChip(
                            label: Text(sport),
                            selected: selected,
                            selectedColor:
                                AppTheme.accent.withValues(alpha: 0.22),
                            checkmarkColor: AppTheme.accentDeep,
                            onSelected: (val) {
                              setState(() {
                                if (val) {
                                  _selectedFavoriteSports.add(sport);
                                } else {
                                  _selectedFavoriteSports.remove(sport);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                      LiquidGlassButton(
                        label: 'Save Changes',
                        isLoading: _isLoading,
                        onPressed: _saveProfile,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
