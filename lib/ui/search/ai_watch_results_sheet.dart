import 'dart:io';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_watch_candidate.dart';
import 'package:wristcheck/model/enums/movement_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/case_material_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/wr_units_enum.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class AiWatchResultSelection {
  const AiWatchResultSelection({
    this.candidate,
    this.candidateIndex = 0,
    this.useAttachedPhoto = false,
    this.enterManually = false,
  });

  final AiWatchCandidate? candidate;
  final int candidateIndex;
  final bool useAttachedPhoto;
  final bool enterManually;
}

class AiWatchResultsSheet extends StatefulWidget {
  const AiWatchResultsSheet({
    super.key,
    required this.candidates,
    this.attachedPhoto,
  });

  final List<AiWatchCandidate> candidates;
  final File? attachedPhoto;

  @override
  State<AiWatchResultsSheet> createState() => _AiWatchResultsSheetState();
}

class _AiWatchResultsSheetState extends State<AiWatchResultsSheet> {
  late bool _useAttachedPhoto;

  @override
  void initState() {
    super.initState();
    _useAttachedPhoto = widget.attachedPhoto != null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(15),
        topRight: Radius.circular(15),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Center(
            widthFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.aiResultsTitle,
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.aiResultsSubtitle,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).hintColor,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const Divider(thickness: 2),
                    if (widget.attachedPhoto != null) ...[
                      Card(
                        elevation: 1,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: SwitchListTile(
                          secondary: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              widget.attachedPhoto!,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.watch, size: 32),
                            ),
                          ),
                          title: Text(l10n.aiUsePhotoAsFrontImage),
                          value: _useAttachedPhoto,
                          onChanged: (val) {
                            setState(() {
                              _useAttachedPhoto = val;
                            });
                          },
                        ),
                      ),
                    ],
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: widget.candidates.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          return _buildCandidateCard(
                            context,
                            widget.candidates[index],
                            index,
                          );
                        },
                      ),
                    ),
                    const Divider(thickness: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const FaIcon(FontAwesomeIcons.magnifyingGlass, size: 15),
                          label: Text(l10n.aiSearchAgainButton),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(
                            const AiWatchResultSelection(enterManually: true),
                          ),
                          child: Text(l10n.addWatchManuallyTitle),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCandidateCard(
    BuildContext context,
    AiWatchCandidate candidate,
    int index,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final specChips = _buildSpecChips(context, candidate);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _selectCandidate(candidate, index),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${candidate.manufacturer} ${candidate.model}',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        if (candidate.referenceNumber != null ||
                            candidate.year != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            [
                              if (candidate.referenceNumber != null)
                                'Ref. ${candidate.referenceNumber}',
                              if (candidate.year != null) '${candidate.year}',
                            ].join(' • '),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context).hintColor,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildConfidenceBadge(context, candidate.confidence),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                candidate.matchSummary,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (specChips.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: specChips,
                ),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: () => _selectCandidate(candidate, index),
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(l10n.aiSelectMatchButton),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectCandidate(AiWatchCandidate candidate, int index) {
    Navigator.of(context).pop(
      AiWatchResultSelection(
        candidate: candidate,
        candidateIndex: index,
        useAttachedPhoto: widget.attachedPhoto != null && _useAttachedPhoto,
      ),
    );
  }

  Widget _buildConfidenceBadge(BuildContext context, AiConfidence confidence) {
    final l10n = AppLocalizations.of(context)!;
    final Color color;
    final String label;

    switch (confidence) {
      case AiConfidence.high:
        color = Colors.green;
        label = l10n.aiConfidenceHigh;
        break;
      case AiConfidence.medium:
        color = Colors.orange;
        label = l10n.aiConfidenceMedium;
        break;
      case AiConfidence.low:
        color = Colors.blueGrey;
        label = l10n.aiConfidenceLow;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  List<Widget> _buildSpecChips(
    BuildContext context,
    AiWatchCandidate candidate,
  ) {
    final chips = <String>[];

    if (candidate.caseDiameter != null) {
      chips.add('${WristCheckFormatter.getLocalizedDecimal(candidate.caseDiameter)} mm');
    }
    if (candidate.movement != 'Not Entered') {
      chips.add(
        MovementEnumLocalization.fromDbString(candidate.movement)
            .toLocalizedString(context),
      );
    }
    if (candidate.caseMaterial != 'Not Entered') {
      chips.add(
        CaseMaterialEnumLocalization.fromDbString(candidate.caseMaterial)
            .toLocalizedString(context),
      );
    }
    if (candidate.waterResistance != null) {
      final wrUnit = Get.isRegistered<WristCheckController>()
          ? Get.find<WristCheckController>().waterResistanceUnit.value
          : WRUnitsEnum.metres;
      final value = wrUnit == WRUnitsEnum.feet
          ? (candidate.waterResistance! * 3.28084).round()
          : candidate.waterResistance!;
      chips.add('$value ${wrUnit.toLocalizedString(context)}');
    }
    if (candidate.primaryColour != null && candidate.primaryColour!.isNotEmpty) {
      chips.add(candidate.primaryColour!);
    }
    if (candidate.powerReserve != null) {
      chips.add('${candidate.powerReserve}h');
    }

    return chips
        .map(
          (text) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        )
        .toList();
  }
}
