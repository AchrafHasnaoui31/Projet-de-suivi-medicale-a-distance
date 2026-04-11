import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';

/// Avatar: network URL, local preview path, or default. Optional camera/gallery pick.
class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    Key? key,
    this.size = 60,
    this.editable = true,
    this.imageUrl,
    this.localFilePath,
    this.onPhotoPicked,
    this.onTap,
  }) : super(key: key);

  final double size;
  final bool editable;

  /// Firestore `profilePhotoUrl` (https).
  final String? imageUrl;

  /// Local file path (e.g. registration preview).
  final String? localFilePath;

  /// When set with [editable], opens camera/gallery and passes the picked file.
  final Future<void> Function(XFile file)? onPhotoPicked;

  /// Called after internal pick handling, or for custom behavior when not picking.
  final VoidCallback? onTap;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickFrom(ImageSource source) async {
    final XFile? image = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (image == null || !mounted) return;
    if (widget.onPhotoPicked != null) {
      await widget.onPhotoPicked!(image);
    }
    widget.onTap?.call();
    if (mounted) setState(() {});
  }

  void _openPickerSheet() {
    if (!widget.editable || widget.onPhotoPicked == null) {
      widget.onTap?.call();
      return;
    }

    final loc = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                loc?.t('choose_profile_photo') ?? 'Profile photo',
                style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _PickerTile(
                    icon: Icons.camera_alt_rounded,
                    label: loc?.t('camera') ?? 'Camera',
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickFrom(ImageSource.camera);
                    },
                  ),
                  _PickerTile(
                    icon: Icons.photo_library_rounded,
                    label: loc?.t('gallery') ?? 'Gallery',
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickFrom(ImageSource.gallery);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.editable && widget.onPhotoPicked != null
          ? _openPickerSheet
          : widget.onTap,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(widget.size * 0.25),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.2),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(widget.size * 0.23),
              child: _buildImage(),
            ),
            if (widget.editable && widget.onPhotoPicked != null)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: widget.size * 0.3,
                  height: widget.size * 0.3,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(widget.size * 0.15),
                    border: Border.all(color: AppColors.surface, width: 2),
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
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

  Widget _buildImage() {
    final local = widget.localFilePath?.trim() ?? '';
    if (local.isNotEmpty) {
      final f = File(local);
      if (f.existsSync()) {
        return Image.file(
          f,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _defaultAvatar(),
        );
      }
    }

    final url = widget.imageUrl?.trim() ?? '';
    if (url.isNotEmpty) {
      return Image.network(
        url,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: AppColors.primary.withValues(alpha: 0.15),
            alignment: Alignment.center,
            child: SizedBox(
              width: widget.size * 0.35,
              height: widget.size * 0.35,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _defaultAvatar(),
      );
    }

    return _defaultAvatar();
  }

  Widget _defaultAvatar() {
    return Image.asset(
      'assets/images/profile_avatar.png',
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: AppColors.primary.withValues(alpha: 0.2),
        alignment: Alignment.center,
        child: Icon(
          Icons.person_rounded,
          color: AppColors.primary,
          size: widget.size * 0.5,
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppColors.primary, size: 32),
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
      ),
    );
  }
}
