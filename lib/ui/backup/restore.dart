import 'dart:io';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/copy/dialogs.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/backup_restore_methods.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/util/ad_widget_helper.dart';

class Restore extends StatefulWidget {
  const Restore({
    Key? key,
    this.pickDirectoryOverride,
    this.restoreImagesOverride,
  }) : super(key: key);

  final Future<String?> Function()? pickDirectoryOverride;
  final Future<ImageRestoreResult> Function(String directoryPath)?
      restoreImagesOverride;

  @override
  State<Restore> createState() => _RestoreState();
}

class _RestoreState extends State<Restore> {
  FirebaseAnalytics? get _analytics {
    try {
      return FirebaseAnalytics.instance;
    } catch (_) {
      return null;
    }
  }

  File? _backupFile;
  ImageRestoreResult? _lastImageRestoreResult;
  BannerAd? banner;
  bool purchaseStatus = WristCheckPreferences.getAppPurchasedStatus() ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!purchaseStatus) {
      final adState = Provider.of<AdState>(context);
      adState.initialization.then((status) {
        if (!mounted) return;
        setState(() {
          banner = BannerAd(
              adUnitId: WristCheckConfig.prodBuild == false
                  ? adState.getTestAds
                  : AdUnits.restorePageBannerAdUnitID,
              size: AdSize.banner,
              request: const AdRequest(),
              listener: adState.adListener)
            ..load();
        });
      });
    }
  }

  @override
  void initState() {
    try {
      _analytics?.setAnalyticsCollectionEnabled(true);
    } catch (_) {}
    super.initState();
  }

  Future<void> _handleRestoreWatchImages(AppLocalizations l) async {
    try {
      await _analytics?.logEvent(name: "restore_watch_images_tapped");
    } catch (_) {}

    final String? selectedDir = await (widget.pickDirectoryOverride != null
        ? widget.pickDirectoryOverride!()
        : BackupRestoreMethods.pickImageRestoreDirectory());

    if (selectedDir == null || selectedDir.trim().isEmpty || !mounted) {
      return;
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(l.restoringWatchImages)),
            ],
          ),
        ),
      ),
    );

    try {
      final ImageRestoreResult result =
          await (widget.restoreImagesOverride != null
              ? widget.restoreImagesOverride!(selectedDir)
              : BackupRestoreMethods.restoreWatchImagesFromDirectory(
                  selectedDir));

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      setState(() {
        _lastImageRestoreResult = result;
      });

      await _showImageRestoreResultDialog(l, result);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l.restoreImagesFailedTitle),
          content: Text(e.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l.ok),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _showImageRestoreResultDialog(
    AppLocalizations l,
    ImageRestoreResult result,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.restoreImagesCompleteTitle),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (result.databaseWasEmpty) ...[
                  Text(
                    l.restoreImagesNoWatchesWarning,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _buildResultCountRow('Total files scanned', result.totalFilesScanned),
                _buildResultCountRow('Images restored', result.restoredCount),
                _buildResultCountRow('  • Matched by watch path', result.matchedByPathCount),
                _buildResultCountRow('  • Linked by filename', result.matchedByFilenameCount),
                _buildResultCountRow('Watches updated', result.watchesUpdatedCount),
                _buildResultCountRow('Rejected files', result.rejectedCount),
                if (result.rejectedFiles.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 6),
                  Text(
                    'Rejected file details:',
                    style: Theme.of(dialogContext)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  ...result.rejectedFiles.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.fileName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            item.reason,
                            style: Theme.of(dialogContext)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l.ok),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCountRow(String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label)),
          Text(
            count.toString(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    try {
      _analytics?.logScreenView(screenName: "restore");
    } catch (_) {}
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(child: Text(l.restore)),
        actions: [
          IconButton(
              icon: const Icon(Icons.help_outline),
              onPressed: () {
                WristCheckDialogs.getBackupHelpDialog();
              })
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 16),
                  Card(
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2.0, right: 12.0),
                            child: Icon(Icons.info_outline, size: 22),
                          ),
                          Expanded(
                            child: Text(
                              l.restoreOrderGuidance,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '1. ${l.restoreDatabase}',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l.pleaseSelectFile,
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    child: Column(
                      children: [
                        Padding(
                          padding: _textPadding(),
                          child: Text(l.selectFile),
                        ),
                        Padding(
                          padding: _imagePadding(),
                          child: const FaIcon(FontAwesomeIcons.fileCircleCheck),
                        )
                      ],
                    ),
                    onPressed: () async {
                      await _analytics?.logEvent(name: "pick_backup_to_restore");
                      await BackupRestoreMethods.pickBackupFile().then((value) {
                        setState(() {
                          _backupFile = value;
                        });
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  _backupFile != null
                      ? Text(
                          "${l.fileSelected} $_backupFile. \n\n${l.readyToLoad}",
                          textAlign: TextAlign.center,
                        )
                      : const SizedBox.shrink(),
                  if (_backupFile != null) ...[
                    const SizedBox(height: 16),
                    ElevatedButton(
                        child: Column(
                          children: [
                            Padding(
                              padding: _textPadding(),
                              child: Text(l.restoreFromBackup),
                            ),
                            Padding(
                              padding: _imagePadding(),
                              child: const FaIcon(FontAwesomeIcons.fileImport),
                            )
                          ],
                        ),
                        onPressed: () async {
                          await _analytics?.logEvent(name: "initiate_restore");
                          WristCheckDialogs.getConfirmRestoreDialog(_backupFile!);
                        }),
                  ],
                  const SizedBox(height: 20),
                  const Divider(thickness: 2),
                  const SizedBox(height: 20),
                  Text(
                    '2. ${l.restoreWatchImages}',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l.restoreWatchImagesGuidance,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _handleRestoreWatchImages(l),
                    child: Column(
                      children: [
                        Padding(
                          padding: _textPadding(),
                          child: Text(l.restoreWatchImages),
                        ),
                        Padding(
                          padding: _imagePadding(),
                          child: const FaIcon(FontAwesomeIcons.images),
                        ),
                      ],
                    ),
                  ),
                  if (_lastImageRestoreResult != null) ...[
                    const SizedBox(height: 20),
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.restoreImagesCompleteTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            _buildResultCountRow(
                              'Total files scanned',
                              _lastImageRestoreResult!.totalFilesScanned,
                            ),
                            _buildResultCountRow(
                              'Images restored',
                              _lastImageRestoreResult!.restoredCount,
                            ),
                            _buildResultCountRow(
                              '  • Matched by watch path',
                              _lastImageRestoreResult!.matchedByPathCount,
                            ),
                            _buildResultCountRow(
                              '  • Linked by filename',
                              _lastImageRestoreResult!.matchedByFilenameCount,
                            ),
                            _buildResultCountRow(
                              'Watches updated',
                              _lastImageRestoreResult!.watchesUpdatedCount,
                            ),
                            _buildResultCountRow(
                              'Rejected files',
                              _lastImageRestoreResult!.rejectedCount,
                            ),
                            if (_lastImageRestoreResult!
                                .rejectedFiles.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      _showImageRestoreResultDialog(
                                    l,
                                    _lastImageRestoreResult!,
                                  ),
                                  child: const Text('View rejected files'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          purchaseStatus
              ? const SizedBox(height: 0)
              : AdWidgetHelper.buildSmallAdSpace(banner, context),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  EdgeInsets _imagePadding() {
    return const EdgeInsets.fromLTRB(0, 0, 0, 10);
  }

  EdgeInsets _textPadding() {
    return const EdgeInsets.all(8.0);
  }
}
