import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.authController});

  final AuthController authController;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  bool _savingProfile = false;
  bool _savingPassword = false;
  String? _error;

  final _shopNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  final _currentPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  String? _logoUrl;
  Uint8List? _pickedLogoBytes;
  String? _pickedLogoName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _contactCtrl.dispose();
    _locationCtrl.dispose();
    _emailCtrl.dispose();
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Bee2BixApi.instance.shopProfile();
      final p = asMap(res['profile']);
      if (!mounted) return;
      _shopNameCtrl.text = asString(p['shop_name']);
      _ownerNameCtrl.text = asString(p['owner_name']);
      _contactCtrl.text = asString(p['contact_no']);
      _locationCtrl.text = asString(p['location']);
      _emailCtrl.text = asString(p['email']);
      setState(() {
        _logoUrl = p['shop_logo_url']?.toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    try {
      final res = await Bee2BixApi.instance.updateShopProfile(
        shopName: _shopNameCtrl.text,
        ownerName: _ownerNameCtrl.text,
        contactNo: _contactCtrl.text,
        location: _locationCtrl.text,
        email: _emailCtrl.text,
        shopLogoBytes: _pickedLogoBytes,
        shopLogoName: _pickedLogoName,
      );
      await widget.authController.refreshProfile();
      if (!mounted) return;
      setState(() {
        _pickedLogoBytes = null;
        _pickedLogoName = null;
      });
      showBeeSnack(context, asString(res['message'], 'Profile updated!'));
      _load();
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _savePassword() async {
    if (_newPassCtrl.text.length < 8) {
      showBeeSnack(context, 'New password must be at least 8 characters.', isError: true);
      return;
    }
    if (_newPassCtrl.text != _confirmPassCtrl.text) {
      showBeeSnack(context, 'Passwords do not match.', isError: true);
      return;
    }
    setState(() => _savingPassword = true);
    try {
      final res = await Bee2BixApi.instance.updatePassword(
        currentPassword: _currentPassCtrl.text,
        password: _newPassCtrl.text,
        passwordConfirmation: _confirmPassCtrl.text,
      );
      if (!mounted) return;
      _currentPassCtrl.clear();
      _newPassCtrl.clear();
      _confirmPassCtrl.clear();
      showBeeSnack(context, asString(res['message'], 'Password updated!'));
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Shop Profile')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: BeeColors.navy))
          : _error != null
              ? ErrorRetryView(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    BeeCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _pickedLogoBytes != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Image.memory(
                                        _pickedLogoBytes!,
                                        width: 62,
                                        height: 62,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : BeeNetworkAvatar(
                                      imageUrl: _logoUrl,
                                      fallbackText: _shopNameCtrl.text,
                                      size: 62,
                                      radius: 16,
                                    ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _shopNameCtrl.text.isEmpty ? 'Shop Profile' : _shopNameCtrl.text,
                                      style: BeeTypography.heading(size: 17),
                                    ),
                                    const SizedBox(height: 6),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        final picker = ImagePicker();
                                        final picked = await picker.pickImage(
                                          source: ImageSource.gallery,
                                          imageQuality: 80,
                                        );
                                        if (picked != null) {
                                          final bytes = await picked.readAsBytes();
                                          setState(() {
                                            _pickedLogoBytes = bytes;
                                            _pickedLogoName = picked.name;
                                          });
                                        }
                                      },
                                      icon: const Icon(Icons.photo_camera_outlined, size: 16),
                                      label: const Text('Change Shop Logo'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(controller: _shopNameCtrl, decoration: const InputDecoration(labelText: 'Shop Name')),
                          const SizedBox(height: 12),
                          TextField(controller: _ownerNameCtrl, decoration: const InputDecoration(labelText: 'Owner Name')),
                          const SizedBox(height: 12),
                          TextField(controller: _contactCtrl, decoration: const InputDecoration(labelText: 'Contact Number')),
                          const SizedBox(height: 12),
                          TextField(controller: _locationCtrl, decoration: const InputDecoration(labelText: 'Location / Address')),
                          const SizedBox(height: 12),
                          TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Login Email')),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _savingProfile ? null : _saveProfile,
                              child: _savingProfile
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: BeeColors.honey),
                                    )
                                  : const Text('Save Shop Profile'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    BeeCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Change Password', style: BeeTypography.heading(size: 16.5)),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _currentPassCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(labelText: 'Current Password'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _newPassCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(labelText: 'New Password (min 8 chars)'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirmPassCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(labelText: 'Confirm New Password'),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: OutlinedButton(
                              onPressed: _savingPassword ? null : _savePassword,
                              child: _savingPassword
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Text('Update Password'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
