import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:wristcheck/l10n/app_localizations.dart';

enum AddWatchMethod {
  manual,
  aiPhoto,
  aiText,
}

class AddWatchOptionSheet extends StatelessWidget {
  const AddWatchOptionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Material(
      color: Get.isDarkMode ? Colors.grey[600] : Colors.white38,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(15),
        topRight: Radius.circular(15),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(15, 15, 15, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.addWatchMethodTitle,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Divider(thickness: 2),
              ListTile(
                leading: const FaIcon(FontAwesomeIcons.cameraRetro),
                title: Text(
                  l10n.searchByPhotoTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                subtitle: Text(l10n.searchByPhotoSubtitle),
                trailing: const FaIcon(FontAwesomeIcons.chevronRight, size: 16),
                onTap: () => Navigator.of(context).pop(AddWatchMethod.aiPhoto),
              ),
              const Divider(thickness: 2),
              ListTile(
                leading: const FaIcon(FontAwesomeIcons.magnifyingGlass),
                title: Text(
                  l10n.searchByMakeModelTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                subtitle: Text(l10n.searchByMakeModelSubtitle),
                trailing: const FaIcon(FontAwesomeIcons.chevronRight, size: 16),
                onTap: () => Navigator.of(context).pop(AddWatchMethod.aiText),
              ),
              const Divider(thickness: 2),
              ListTile(
                leading: const FaIcon(FontAwesomeIcons.penToSquare),
                title: Text(
                  l10n.addWatchManuallyTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                subtitle: Text(l10n.addWatchManuallySubtitle),
                trailing: const FaIcon(FontAwesomeIcons.chevronRight, size: 16),
                onTap: () => Navigator.of(context).pop(AddWatchMethod.manual),
              ),
              const Divider(thickness: 2),
            ],
          ),
        ),
      ),
    );
  }
}
