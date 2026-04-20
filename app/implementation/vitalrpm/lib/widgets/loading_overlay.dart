import 'package:flutter/material.dart';
import 'package:smarthealth/const/color_const.dart';

class LoadingOverlay {
  LoadingOverlay._create(this._context);

  factory LoadingOverlay.of(BuildContext context) {
    return LoadingOverlay._create(context);
  }

  BuildContext _context;

  void hide() {
    final nav = Navigator.of(_context, rootNavigator: true);
    if (nav.canPop()) {
      nav.pop();
    }
  }

  void show() {
    showDialog(
      barrierDismissible: false,
      context: _context,
      useRootNavigator: true,
      useSafeArea: false,
      builder: (BuildContext context) {
        return _FullScreenLoader();
      },
    );
  }

  Future<T> during<T>(Future<T> future) {
    show();
    return future.whenComplete(() => hide());
  }
}

class _FullScreenLoader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Full-size overlay avoids layout issues on some devices (narrow Container only).
    return Material(
      type: MaterialType.transparency,
      child: SizedBox.expand(
        child: ColoredBox(
          color: AppColors.darkBlue.withValues(alpha: 0.22),
          child: Center(
            child: CircularProgressIndicator(
              color: AppColors.textWhite,
            ),
          ),
        ),
      ),
    );
  }
}
