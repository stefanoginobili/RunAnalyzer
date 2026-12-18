import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/models/llm_prompt_export.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';
import 'llm_prompt_preview_dialog.dart';

class LlmPromptExportCard extends StatefulWidget {
  final AppController controller;

  const LlmPromptExportCard({
    super.key,
    required this.controller,
  });

  @override
  State<LlmPromptExportCard> createState() => _LlmPromptExportCardState();
}

class _LlmPromptExportCardState extends State<LlmPromptExportCard> {
  bool _isCopied = false;
  Timer? _copiedResetTimer;

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleCopy(LlmPromptPackage pkg) async {
    final ok = await widget.controller.copyCompactLlmPrompt();
    if (!mounted) return;
    final s = AppStrings.of(widget.controller.locale);
    if (ok) {
      _copiedResetTimer?.cancel();
      setState(() => _isCopied = true);
      _copiedResetTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted) {
          setState(() => _isCopied = false);
        }
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(s.llmExportCopiedToast(pkg.estimatedTokens)),
          backgroundColor: LabTheme.optimalGreenBg,
          duration: const Duration(milliseconds: 2500),
        ),
      );
    } else {
      await showLlmPromptPreviewDialog(
        context,
        controller: widget.controller,
        package: pkg,
        clipboardFallbackMode: true,
      );
    }
  }

  Future<void> _handleDownload1Hz() async {
    await widget.controller.downloadFull1HzLlmPrompt();
  }

  Future<void> _handlePreview(LlmPromptPackage pkg) {
    return showLlmPromptPreviewDialog(
      context,
      controller: widget.controller,
      package: pkg,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final activity = controller.analyzedActivity;
        final pkg = controller.compactLlmPromptPackage;
        if (activity == null || pkg == null) {
          return const SizedBox.shrink();
        }

        final s = AppStrings.of(controller.locale);
        final viewportWidth = MediaQuery.sizeOf(context).width;
        final isStacked = viewportWidth < 720.0;
        final isHeaderStacked = viewportWidth < 980.0;
        final isMobile = Responsive.isMobile(context);
        final autoSec = controller.autoLlmBinWidthSec;
        final estimateText = pkg.granularity == LlmExportGranularity.lapsOnly
            ? s.llmExportTokensLapsOnly(pkg.estimatedTokens, pkg.lapCount)
            : s.llmExportTokensEst(pkg.estimatedTokens, pkg.rowCount);
        final rawCount = activity.rawActivity.records.length;

        return Container(
          key: const ValueKey('llm_export_footer_card'),
          decoration: BoxDecoration(
            color: LabTheme.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: LabTheme.primaryCyan.withOpacity(0.28),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.28),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: EdgeInsets.all(isMobile ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Band
              _buildHeaderBand(s, isHeaderStacked),
              const SizedBox(height: 14),
              const Divider(height: 1, color: LabTheme.border),
              const SizedBox(height: 14),

              // Controls & Actions Band
              if (isStacked)
                _buildStackedControlsAndActions(
                  s: s,
                  pkg: pkg,
                  autoSec: autoSec,
                  estimateText: estimateText,
                  rawCount: rawCount,
                )
              else
                _buildDesktopControlsAndActions(
                  s: s,
                  pkg: pkg,
                  autoSec: autoSec,
                  estimateText: estimateText,
                  rawCount: rawCount,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeaderBand(AppStrings s, bool isStacked) {
    final titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.auto_awesome_outlined,
              size: 18,
              color: LabTheme.primaryCyan,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.llmExportCardTitle,
                style: const TextStyle(
                  color: LabTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          s.llmExportCardSubtitle,
          style: const TextStyle(
            color: LabTheme.textSecondary,
            fontSize: 12,
            height: 1.35,
          ),
        ),
      ],
    );

    final badges = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _buildTrustBadge(
          key: const ValueKey('llm_export_privacy_badge'),
          icon: Icons.lock_outline,
          label: s.llmExportPrivacyBadge,
          color: LabTheme.optimalGreen,
        ),
        _buildTrustBadge(
          key: const ValueKey('llm_export_zero_derived_badge'),
          icon: Icons.verified_outlined,
          label: s.llmExportZeroDerivedBadge,
          color: LabTheme.primaryCyan,
        ),
      ],
    );

    if (isStacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleCol,
          const SizedBox(height: 10),
          badges,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleCol),
        const SizedBox(width: 16),
        badges,
      ],
    );
  }

  Widget _buildTrustBadge({
    required Key key,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopControlsAndActions({
    required AppStrings s,
    required LlmPromptPackage pkg,
    required int autoSec,
    required String estimateText,
    required int rawCount,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  s.llmExportResolutionLabel.toUpperCase(),
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                _buildGranularitySelector(s, autoSec, isStacked: false),
              ],
            ),
            _buildTokenEstimatePill(estimateText),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildCopyButton(s, pkg, fullWidth: false),
            _buildDownloadButton(s, fullWidth: false),
            _buildPreviewButton(s, pkg),
            Text(
              s.llmExportDownload1HzMetaHint(rawCount),
              style: const TextStyle(
                color: LabTheme.textMuted,
                fontSize: 11,
                height: 1.3,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStackedControlsAndActions({
    required AppStrings s,
    required LlmPromptPackage pkg,
    required int autoSec,
    required String estimateText,
    required int rawCount,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.llmExportResolutionLabel.toUpperCase(),
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 8),
        _buildGranularitySelector(s, autoSec, isStacked: true),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: _buildTokenEstimatePill(estimateText),
        ),
        const SizedBox(height: 12),
        _buildCopyButton(s, pkg, fullWidth: true),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildDownloadButton(s, fullWidth: false),
            _buildPreviewButton(s, pkg),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          s.llmExportDownload1HzMetaHint(rawCount),
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 11,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  Widget _buildGranularitySelector(
    AppStrings s,
    int autoSec, {
    required bool isStacked,
  }) {
    final active = widget.controller.llmExportGranularity;
    final options = <(LlmExportGranularity, String, Key)>[
      (
        LlmExportGranularity.auto,
        s.llmExportResAuto(autoSec),
        const ValueKey('llm_export_granularity_auto'),
      ),
      (
        LlmExportGranularity.s10,
        s.llmExportRes10s,
        const ValueKey('llm_export_granularity_10s'),
      ),
      (
        LlmExportGranularity.s30,
        s.llmExportRes30s,
        const ValueKey('llm_export_granularity_30s'),
      ),
      (
        LlmExportGranularity.lapsOnly,
        s.llmExportResLapsOnly,
        const ValueKey('llm_export_granularity_laps_only'),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: LabTheme.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final (granularity, label, key) in options)
            _buildGranularityOption(
              key: key,
              label: label,
              selected: active == granularity,
              isStacked: isStacked,
              onTap: () => widget.controller.setLlmExportGranularity(granularity),
            ),
        ],
      ),
    );
  }

  Widget _buildGranularityOption({
    required Key key,
    required String label,
    required bool selected,
    required bool isStacked,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? LabTheme.primaryCyan.withOpacity(0.22)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: isStacked ? 44 : 34,
            minWidth: isStacked ? 64 : 48,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isStacked ? 12 : 11,
            vertical: isStacked ? 11 : 7,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected
                  ? LabTheme.primaryCyan.withOpacity(0.85)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? LabTheme.primaryCyan : LabTheme.textSecondary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTokenEstimatePill(String estimateText) {
    return Container(
      key: const ValueKey('llm_export_token_estimate'),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.data_object,
            size: 14,
            color: LabTheme.textSecondary,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              estimateText,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontFamily: 'Roboto',
                fontFeatures: [FontFeature.tabularFigures()],
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCopyButton(
    AppStrings s,
    LlmPromptPackage pkg, {
    required bool fullWidth,
  }) {
    return ElevatedButton.icon(
      key: const ValueKey('llm_export_copy_btn'),
      icon: Icon(
        _isCopied ? Icons.check : Icons.content_copy,
        size: 18,
      ),
      label: Text(
        _isCopied ? s.llmExportCopiedBtn : s.llmExportCopyBtn,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor:
            _isCopied ? LabTheme.optimalGreen : LabTheme.primaryCyan,
        foregroundColor: Colors.black,
        minimumSize: Size(fullWidth ? double.infinity : 0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      onPressed: () => _handleCopy(pkg),
    );
  }

  Widget _buildDownloadButton(AppStrings s, {required bool fullWidth}) {
    return OutlinedButton.icon(
      key: const ValueKey('llm_export_download_1hz_btn'),
      icon: const Icon(Icons.download, size: 17),
      label: Text(
        s.llmExportDownload1HzBtn,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: LabTheme.textPrimary,
        side: const BorderSide(color: LabTheme.borderLight),
        minimumSize: Size(fullWidth ? double.infinity : 0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      onPressed: _handleDownload1Hz,
    );
  }

  Widget _buildPreviewButton(AppStrings s, LlmPromptPackage pkg) {
    return OutlinedButton.icon(
      key: const ValueKey('llm_export_preview_btn'),
      icon: const Icon(Icons.visibility_outlined, size: 17),
      label: Text(
        s.llmExportPreviewBtn,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: LabTheme.primaryCyan,
        side: BorderSide(color: LabTheme.primaryCyan.withOpacity(0.45)),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      onPressed: () => _handlePreview(pkg),
    );
  }
}
