// File: lib/features/profile/screens/edit_profile_screen.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sportmatch_umt/features/auth/services/auth_service.dart';
import 'package:sportmatch_umt/core/services/user_profile_cache.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/utils/sport_assets.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_dropdown.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentPhone;
  final String currentBio;
  final String currentPhotoUrl;
  final String currentEmail;
  final String currentGender;
  final String currentSkillLevel;
  final String currentHomeCity;
  final List<String> currentFavoriteSports;

  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentPhone,
    required this.currentBio,
    required this.currentPhotoUrl,
    required this.currentEmail,
    this.currentGender = '',
    this.currentSkillLevel = '',
    this.currentHomeCity = '',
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
  late TextEditingController _homeCityController;
  late String _selectedGender;
  late String _selectedSkillLevel;
  late List<String> _selectedFavoriteSports;

  File? _imageFile;
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _phoneController = TextEditingController(text: widget.currentPhone);
    final String initialBio =
        widget.currentBio.trim().toLowerCase() == 'umt student'
            ? ''
            : widget.currentBio;
    _bioController = TextEditingController(text: initialBio);
    _emailController = TextEditingController(text: widget.currentEmail);
    _homeCityController = TextEditingController(text: widget.currentHomeCity);
    _selectedGender = widget.currentGender;
    _selectedSkillLevel = widget.currentSkillLevel;
    _selectedFavoriteSports = List<String>.from(widget.currentFavoriteSports);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _emailController.dispose();
    _homeCityController.dispose();
    super.dispose();
  }

  bool get _hasPasswordProvider {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    return user.providerData.any((p) => p.providerId == 'password');
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? errorMsg;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change Password'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (errorMsg != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.danger.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          errorMsg!,
                          style: const TextStyle(
                            color: AppTheme.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    TextField(
                      controller: currentCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Current Password',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'New Password',
                        hintText: 'At least 6 characters',
                        prefixIcon: Icon(Icons.lock_reset_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm New Password',
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final currentPw = currentCtrl.text;
                          final newPw = newCtrl.text;
                          final confirmPw = confirmCtrl.text;
                          if (currentPw.isEmpty) {
                            setDialogState(() =>
                                errorMsg = 'Enter your current password.');
                            return;
                          }
                          if (newPw.length < 6) {
                            setDialogState(() => errorMsg =
                                'New password must be at least 6 characters.');
                            return;
                          }
                          if (newPw != confirmPw) {
                            setDialogState(() =>
                                errorMsg = 'New passwords do not match.');
                            return;
                          }
                          setDialogState(() {
                            saving = true;
                            errorMsg = null;
                          });
                          final err = await AuthService().changePassword(
                            currentPassword: currentPw,
                            newPassword: newPw,
                          );
                          if (!dialogContext.mounted) return;
                          if (err == null) {
                            Navigator.pop(dialogContext);
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Password updated successfully!',
                                  ),
                                  backgroundColor: AppTheme.accentDeep,
                                ),
                              );
                            }
                          } else {
                            setDialogState(() {
                              saving = false;
                              errorMsg = err;
                            });
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Update'),
                ),
              ],
            );
          },
        );
      },
    );

    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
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

    final String trimmedPhone = _phoneController.text.trim();
    if (trimmedPhone.isNotEmpty) {
      final String digitsOnly = trimmedPhone.replaceAll(RegExp(r'\D'), '');
      if (!RegExp(r'^[+\d\s\-()]{7,20}$').hasMatch(trimmedPhone) ||
          digitsOnly.length < 7) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter a valid phone number (at least 7 digits).'),
            backgroundColor: AppTheme.warning,
          ),
        );
        return;
      }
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

        // Refresh Auth user first so any recently verified email is synced.
        try {
          await currentUser?.reload();
        } catch (_) {}
        final User? refreshedUser = FirebaseAuth.instance.currentUser;
        // Only store the verified Auth email in Firestore.
        final String syncedEmail =
            refreshedUser?.email ?? widget.currentEmail;

        // Lock gender once set so users cannot change it after initial selection.
        final String finalGender = widget.currentGender.isNotEmpty
            ? widget.currentGender
            : _selectedGender;

        final String trimmedBio = _bioController.text.trim();
        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'name': trimmedName,
          'phone': _phoneController.text.trim(),
          'bio': trimmedBio.isEmpty ? 'Ready to play!' : trimmedBio,
          'email': syncedEmail,
          'photoUrl': photoUrl,
          'gender': finalGender,
          'skillLevel': _selectedSkillLevel,
          'homeCity': _homeCityController.text.trim(),
          'favoriteSports': _selectedFavoriteSports,
        }, SetOptions(merge: true));

        UserProfileCache.update(
          userId,
          name: trimmedName,
          photoUrl: photoUrl,
        );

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
      final bool isDark = Theme.of(context).brightness == Brightness.dark;
      avatarWidget = UserAvatar(
        photoUrl: widget.currentPhotoUrl,
        size: 116,
        backgroundColor:
            isDark ? const Color(0xFF262B36) : const Color(0xFFF1F0EC),
        iconSize: 58,
        iconColor: isDark ? Colors.white : AppTheme.primary,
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
                          hintText: 'Ready to play!',
                          prefixIcon: Icon(Icons.info_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _homeCityController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Home City / Area',
                          hintText: 'e.g. Kuala Nerus, Petaling Jaya',
                          prefixIcon: Icon(Icons.location_city_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LiquidGlassDropdown<String>(
                        value: const [
                          '',
                          ...SportAssets.skillLevels,
                        ].contains(_selectedSkillLevel)
                            ? _selectedSkillLevel
                            : '',
                        labelText: 'Typical Skill Level',
                        prefixIcon: Icons.trending_up_rounded,
                        options: const [
                          LiquidGlassDropdownOption(
                            value: '',
                            label: 'Not specified',
                            subtitle: 'Keep skill level hidden',
                            icon: Icons.remove_circle_outline_rounded,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Casual',
                            label: 'Casual',
                            subtitle: 'Playing for fun and fitness',
                            icon: Icons.sentiment_satisfied_alt_rounded,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Beginner',
                            label: 'Beginner',
                            subtitle: 'Learning the basics with friendly rallies',
                            icon: Icons.school_outlined,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Competitive',
                            label: 'Competitive',
                            subtitle: 'High pace and structured play',
                            icon: Icons.emoji_events_outlined,
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedSkillLevel = val);
                        },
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
                        LiquidGlassDropdown<String?>(
                          value: _selectedGender.isEmpty
                              ? null
                              : _selectedGender,
                          labelText: 'Gender (Required)',
                          hintText: 'Choose your gender',
                          helperText:
                              'Once saved, your gender cannot be changed.',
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
                if (_hasPasswordProvider) ...[
                  const SizedBox(height: 16),
                  LiquidGlassCard(
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 4),
                      leading: const Icon(Icons.lock_reset_rounded),
                      title: const Text(
                        'Change Password',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: const Text(
                        'Update your email/password login credentials',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _showChangePasswordDialog,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
