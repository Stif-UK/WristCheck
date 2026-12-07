import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';

class FirstSyncDialogHelper {
  static bool isDialogOpen = false;

  static void maybeShowFirstSyncDialog(
    BuildContext context, {
    int attempt = 0,
  }) {
    if (!context.mounted || isDialogOpen) return;
    if (!Get.isRegistered<SyncController>()) return;

    final syncController = SyncController.to;
    if (!syncController.shouldShowFirstSyncAlert.value) return;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      if (attempt < 20) {
        Future.delayed(const Duration(milliseconds: 150), () {
          if (context.mounted) {
            maybeShowFirstSyncDialog(context, attempt: attempt + 1);
          }
        });
      }
      return;
    }

    final direction = syncController.firstSyncDirection.value;
    syncController.acknowledgeFirstSyncAlert();

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        unawaited(WristCheckPreferences.markFirstSyncNoticeShown(userId));
      }
    } catch (_) {}

    try {
      unawaited(
        FirebaseAnalytics.instance.logEvent(
          name: 'first_sync_alert_shown',
          parameters: {'direction': direction.name},
        ),
      );
    } catch (_) {}

    isDialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => FirstSyncAlertDialog(direction: direction),
    ).whenComplete(() {
      isDialogOpen = false;
    });
  }
}

class FirstSyncAlertDialog extends StatelessWidget {
  final FirstSyncDirection direction;

  const FirstSyncAlertDialog({
    super.key,
    this.direction = FirstSyncDirection.unknown,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final String bodyText = switch (direction) {
      FirstSyncDirection.download => l.firstSyncAlertBodyDownload,
      FirstSyncDirection.upload => l.firstSyncAlertBodyUpload,
      FirstSyncDirection.bidirectional || FirstSyncDirection.unknown =>
        l.firstSyncAlertBodyGeneral,
    };

    final IconData iconData = switch (direction) {
      FirstSyncDirection.download => Icons.cloud_download_rounded,
      FirstSyncDirection.upload => Icons.cloud_upload_rounded,
      FirstSyncDirection.bidirectional || FirstSyncDirection.unknown =>
        Icons.cloud_sync_rounded,
    };

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              iconData,
              color: colorScheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l.firstSyncAlertTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            bodyText,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.wifi_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.firstSyncKeepOpenTip,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.firstSyncGotItButton),
          ),
        ),
      ],
    );
  }
}
