import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/ui/user/auth_gate.dart';

class SyncStatusBanner extends StatelessWidget {
  final VoidCallback? onTap;

  const SyncStatusBanner({
    super.key,
    this.onTap,
  });

  String _phaseDetailText(SyncController controller, AppLocalizations l) {
    if (controller.currentPhase.value == 'watches') {
      if (controller.imageTotal.value > 0 && controller.imageSynced.value > 0) {
        return '${l.watchImages}: ${controller.imageSynced.value}/${controller.imageTotal.value}';
      }
      return '${l.watchRecords}: ${controller.watchSynced.value}/${controller.watchTotal.value}';
    }
    if (controller.imageTotal.value > 0 && !controller.isImageComplete) {
      return '${l.watchImages}: ${controller.imageSynced.value}/${controller.imageTotal.value}';
    }
    return '${l.accuracyRecords}: ${controller.accuracySynced.value}/${controller.accuracyTotal.value}';
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<SyncController>()) {
      return const SizedBox.shrink();
    }

    return Obx(() {
      final controller = SyncController.to;
      if (!controller.showHomeSyncBanner) {
        return const SizedBox.shrink();
      }

      final l = AppLocalizations.of(context)!;
      final theme = Theme.of(context);
      final colorScheme = theme.colorScheme;
      final double progress = controller.overallProgress;
      final int percent = (progress * 100).round().clamp(0, 100);
      final String title = controller.isFirstSync.value
          ? l.firstSyncBannerTitle
          : l.syncBannerTitle;
      final String etaText = controller.formatEtaText(l);

      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
        child: Material(
          color: theme.brightness == Brightness.dark
              ? colorScheme.surfaceContainerHigh
              : colorScheme.primaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap ??
                () async {
                  await Get.to(() => const AuthGate());
                  SyncController.to.loadUserAvatar();
                },
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (progress > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            '$percent%',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: controller.dismissHomeBanner,
                        child: const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Icon(Icons.close, size: 16),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress > 0 ? progress : null,
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _phaseDetailText(controller, l),
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        etaText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (controller.isFirstSync.value) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.wifi_rounded,
                          size: 13,
                          color: theme.hintColor,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            l.syncBannerKeepOpen,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.hintColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
