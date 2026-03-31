import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../const/color_const.dart';
import '../const/app_styles.dart';

class ProfileAvatar extends StatefulWidget {
  final double size;
  final bool editable;
  final VoidCallback? onTap;

  const ProfileAvatar({
    Key? key,
    this.size = 60,
    this.editable = true,
    this.onTap,
  }) : super(key: key);

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  String? _selectedAvatar;
  final List<String> _avatarOptions = [
    'assets/images/profile_avatar.png',
  ];

  @override
  void initState() {
    super.initState();
    _loadSelectedAvatar();
  }

  Future<void> _loadSelectedAvatar() async {
    final prefs = await SharedPreferences.getInstance();
    final avatarIndex = prefs.getInt('selected_avatar_index') ?? 0;
    if (avatarIndex < _avatarOptions.length) {
      setState(() {
        _selectedAvatar = _avatarOptions[avatarIndex];
      });
    }
  }

  Future<void> _saveSelectedAvatar(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('selected_avatar_index', index);
    setState(() {
      _selectedAvatar = _avatarOptions[index];
    });
    widget.onTap?.call();
  }

  void _showAvatarSelection() {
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
              'Choose Avatar',
              style: AppStyles.heading4.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 1,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: _avatarOptions.length,
              itemBuilder: (context, index) {
                return GestureDetector(
                  onTap: () {
                    _saveSelectedAvatar(index);
                    Navigator.pop(context);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _selectedAvatar == _avatarOptions[index]
                            ? AppColors.primary
                            : AppColors.border,
                        width: _selectedAvatar == _avatarOptions[index] ? 3 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.asset(
                        _avatarOptions[index],
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: AppColors.background,
                            child: Icon(
                              Icons.person,
                              color: AppColors.primary,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.editable ? _showAvatarSelection : widget.onTap,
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
              child: _buildAvatarImage(),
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
                    Icons.edit,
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

  Widget _buildAvatarImage() {
    if (_selectedAvatar != null) {
      return Image.asset(
        _selectedAvatar!,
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
    return Container(
      color: AppColors.primary.withOpacity(0.2),
      child: Icon(
        Icons.person,
        color: AppColors.primary,
        size: widget.size * 0.5,
      ),
    );
  }
}
