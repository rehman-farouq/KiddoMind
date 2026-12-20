import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play in-app updates.
///
/// - Works only for builds installed from Google Play (internal/closed/open
///   testing tracks and production). In debug or sideloaded builds the check
///   fails quietly and nothing is shown.
/// - Checks once per app launch (from the home screen).
/// - Normal updates are "flexible": the child keeps playing while the update
///   downloads, then a small bar asks to restart.
/// - If you mark a release as high priority (4 or 5) in the Play Console
///   (in-app update priority), a full-screen "immediate" update is used.
/// - If the user declines, it is not asked again for [_cooldown].
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const String _kDeclinedAt = 'update_declined_at';
  static const Duration _cooldown = Duration(days: 1);
  static const int _immediatePriority = 4;

  bool _checked = false;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> checkOnStart(BuildContext context) async {
    if (_checked || !_supported) return;
    _checked = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final declinedAt = prefs.getInt(_kDeclinedAt) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - declinedAt < _cooldown.inMilliseconds) return;

      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return;
      }

      final urgent = info.updatePriority >= _immediatePriority;
      if (urgent && info.immediateUpdateAllowed) {
        final result = await InAppUpdate.performImmediateUpdate();
        if (result == AppUpdateResult.userDeniedUpdate) {
          await prefs.setInt(_kDeclinedAt, now);
        }
        return;
      }

      if (info.flexibleUpdateAllowed) {
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success) {
          if (context.mounted) _showRestartBar(context);
        } else if (result == AppUpdateResult.userDeniedUpdate) {
          await prefs.setInt(_kDeclinedAt, now);
        }
      } else if (info.immediateUpdateAllowed) {
        final result = await InAppUpdate.performImmediateUpdate();
        if (result == AppUpdateResult.userDeniedUpdate) {
          await prefs.setInt(_kDeclinedAt, now);
        }
      }
    } catch (e) {
      // Not installed from Play, no network, Play Store missing, etc.
      debugPrint('In-app update check skipped: $e');
    }
  }

  void _showRestartBar(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(days: 1),
          backgroundColor: const Color(0xFF43A047),
          content: const Text(
            '🎉 New version is ready! Restart to get new games and fun.',
          ),
          action: SnackBarAction(
            label: 'RESTART',
            textColor: Colors.white,
            onPressed: () {
              InAppUpdate.completeFlexibleUpdate().catchError((e) {
                debugPrint('completeFlexibleUpdate failed: $e');
              });
            },
          ),
        ),
      );
  }
}
