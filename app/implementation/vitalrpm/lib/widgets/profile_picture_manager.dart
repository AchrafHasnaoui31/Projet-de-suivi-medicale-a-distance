import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../const/color_const.dart';
import '../const/app_styles.dart';

class ProfilePictureManager extends StatefulWidget {
  final double size;
  final bool editable;
  final VoidCallback? onImageChanged;

  const ProfilePictureManager({
    Key? key,
    this.size = 60,
    this.editable = true,
    this.onImageChanged,
  }) : super(key: key);

  @override
  State<ProfilePictureManager> createState() => _ProfilePictureManagerState();
}

class _ProfilePictureManagerState extends State<ProfilePictureManager> {
  String? _profileImagePath;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadProfileImage();
  }

  Future<void> _loadProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    final imagePath = prefs.getString('profile_image_path');
    if (imagePath != null && File(imagePath).existsSync()) {
      setState(() {
        _profileImagePath = imagePath;
      });
    }
  }

  Future<void> _saveProfileImage(String imagePath) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile_image_path', imagePath);
    if (mounted) {
      setState(() {
        _profileImagePath = imagePath;
      });
    }
    widget.onImageChanged?.call();
  }

  /// Copie la photo vers un fichier persistant (les chemins `XFile` du cache
  /// peuvent disparaître après redémarrage de l’app).
  Future<String?> _persistPickedFile(XFile image) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final dest = File(
          '${dir.path}/profile_avatar_display${_fileExtension(image.path)}');
      await File(image.path).copy(dest.path);
      return dest.path;
    } catch (_) {
      return null;
    }
  }

  String _fileExtension(String path) {
    final i = path.lastIndexOf('.');
    if (i <= 0 || i == path.length - 1) return '.jpg';
    return path.substring(i);
  }

  Future<void> _pickImage() async {
    if (!widget.editable) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Choose Profile Picture',
              style: AppStyles.heading4.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ImagePickerOption(
                  icon: Icons.camera_alt,
                  label: 'Camera',
                  onTap: () => _pickFromCamera(),
                ),
                _ImagePickerOption(
                  icon: Icons.photo_library,
                  label: 'Gallery',
                  onTap: () => _pickFromGallery(),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFromCamera() async {
    Navigator.pop(context);
    final XFile? image = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 300,
      maxHeight: 300,
    );
    if (image != null) {
      final permanent = await _persistPickedFile(image);
      await _saveProfileImage(permanent ?? image.path);
    }
  }

  Future<void> _pickFromGallery() async {
    Navigator.pop(context);
    final XFile? image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 300,
      maxHeight: 300,
    );
    if (image != null) {
      final permanent = await _persistPickedFile(image);
      await _saveProfileImage(permanent ?? image.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(widget.size * 0.25),
          border: Border.all(
            color: AppColors.primary.withOpacity(0.2),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(widget.size * 0.23),
              child: _buildProfileImage(),
            ),
            if (widget.editable)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: widget.size * 0.3,
                  height: widget.size * 0.3,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(widget.size * 0.15),
                    border: Border.all(
                      color: AppColors.surface,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.camera_alt,
                    color: AppColors.textWhite,
                    size: widget.size * 0.15,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileImage() {
    if (_profileImagePath != null && File(_profileImagePath!).existsSync()) {
      return Image.file(
        File(_profileImagePath!),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _buildDefaultAvatar();
        },
      );
    } else {
      return _buildDefaultAvatar();
    }
  }

  Widget _buildDefaultAvatar() {
    return Image.asset(
      'assets/images/profile_avatar.png',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: AppColors.primary.withOpacity(0.2),
          child: Icon(
            Icons.person,
            color: AppColors.primary,
            size: widget.size * 0.5,
          ),
        );
      },
    );
  }
}

class _ImagePickerOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ImagePickerOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: AppColors.primary,
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
