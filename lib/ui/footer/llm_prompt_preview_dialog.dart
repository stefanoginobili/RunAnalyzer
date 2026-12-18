import 'package:flutter/material.dart';

import '../../domain/models/llm_prompt_export.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

Future<void> showLlmPromptPreviewDialog(
  BuildContext context, {
  required AppController controller,
  required LlmPromptPackage package,
  bool clipboardFallbackMode = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => LlmPromptPreviewDialog(
      controller: controller,
      package: package,
      clipboardFallbackMode: clipboardFallbackMode,
    ),
  );
}

class LlmPromptPreviewDialog extends StatefulWidget {
  final AppController controller;
  final LlmPromptPackage package;
  final bool clipboardFallbackMode;

  const LlmPromptPreviewDialog({
    super.key,
    required this.controller,
    required this.package,
    this.clipboardFallbackMode = false,
  });

  @override
  State<LlmPromptPreviewDialog> createState() => _LlmPromptPreviewDialogState();
}

class _LlmPromptPreviewDialogState extends State<LlmPromptPreviewDialog> {
  late bool _showFallbackBanner;
  bool _copyConfirmed = false;

  @override
  void initState() {
    super.initState();
    _showFallbackBanner = widget.clipboardFallbackMode;
  }

  Future<void> _handleCopy() async {
    final ok = await widget.controller.textExportAdapter
        .copyTextToClipboard(widget.package.text);
    if (!mounted) return;
    final s = AppStrings.of(widget.controller.locale);
    if (ok) {
      setState(() {
        _copyConfirmed = true;
        _showFallbackBanner = false;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(s.llmExportCopiedToast(widget.package.estimatedTokens)),
          backgroundColor: LabTheme.optimalGreenBg,
        ),
      );
    } else {
      setState(() {
        _copyConfirmed = false;
        _showFallbackBanner = true;
      });
    }
  }

  Future<void> _handleDownload1Hz() async {
    await widget.controller.downloadFull1HzLlmPrompt();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.controller.locale);
    final size = MediaQuery.sizeOf(context);
    final isMobile = Responsive.isMobile(context);
    final pkg = widget.package;

    final String estimateLabel = pkg.granularity == LlmExportGranularity.lapsOnly
        ? s.llmExportTokensLapsOnly(pkg.estimatedTokens, pkg.lapCount)
        : s.llmExportTokensEst(pkg.estimatedTokens, pkg.rowCount);
    final String granularityLabel = _granularityLabel(s, pkg);

    return Dialog(
      key: const ValueKey('llm_export_preview_dialog'),
      backgroundColor: LabTheme.cardSurface,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 28,
        vertical: isMobile ? 16 : 28,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: LabTheme.primaryCyan.withOpacity(0.35),
          width: 1.2,
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 880,
          maxHeight: size.height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 14 : 18,
                isMobile ? 12 : 14,
                isMobile ? 8 : 12,
                10,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 18,
                    color: LabTheme.primaryCyan,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.llmExportPreviewTitle,
                      style: const TextStyle(
                        color: LabTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    color: LabTheme.textSecondary,
                    tooltip: s.llmExportCloseBtn,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Metadata chips
            Padding(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 18),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _metaChip(estimateLabel, LabTheme.primaryCyan),
                  _metaChip(granularityLabel, LabTheme.textSecondary),
                  _metaChip(
                    s.llmExportPreviewLapsChip(pkg.lapCount),
                    LabTheme.textSecondary,
                  ),
                  _metaChip(
                    s.llmExportPreviewCaveatsChip(pkg.triggeredCaveatIds.length),
                    LabTheme.monitorAmber,
                  ),
                ],
              ),
            ),

            if (_showFallbackBanner) ...[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey('llm_export_preview_fallback_banner'),
                margin: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 18),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: LabTheme.monitorAmberBg.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: LabTheme.monitorAmber.withOpacity(0.7),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: LabTheme.monitorAmber,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.llmExportClipboardFallbackHint,
                        style: const TextStyle(
                          color: LabTheme.textPrimary,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 10),
            const Divider(height: 1, color: LabTheme.border),

            // Scrollable monospace prompt viewer
            Expanded(
              child: Container(
                color: LabTheme.background,
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  child: SelectableText(
                    pkg.text,
                    key: const ValueKey('llm_export_preview_text'),
                    style: TextStyle(
                      color: LabTheme.textPrimary,
                      fontFamily: 'Roboto',
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontSize: isMobile ? 11 : 11.5,
                      height: 1.42,
                    ),
                  ),
                ),
              ),
            ),

            const Divider(height: 1, color: LabTheme.border),

            // Footer actions
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 12 : 16,
                vertical: isMobile ? 10 : 12,
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('llm_export_preview_download_btn'),
                    icon: const Icon(Icons.download, size: 17),
                    label: Text(s.llmExportDownload1HzBtn),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LabTheme.textPrimary,
                      side: const BorderSide(color: LabTheme.borderLight),
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    onPressed: _handleDownload1Hz,
                  ),
                  ElevatedButton.icon(
                    key: const ValueKey('llm_export_preview_copy_btn'),
                    icon: Icon(
                      _copyConfirmed ? Icons.check : Icons.content_copy,
                      size: 17,
                    ),
                    label: Text(
                      _copyConfirmed ? s.llmExportCopiedBtn : s.llmExportCopyBtn,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _copyConfirmed
                          ? LabTheme.optimalGreen
                          : LabTheme.primaryCyan,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    onPressed: _handleCopy,
                  ),
                  TextButton(
                    key: const ValueKey('llm_export_preview_close_btn'),
                    style: TextButton.styleFrom(
                      foregroundColor: LabTheme.textSecondary,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(s.llmExportCloseBtn),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _granularityLabel(AppStrings s, LlmPromptPackage pkg) {
    switch (pkg.granularity) {
      case LlmExportGranularity.auto:
        return s.llmExportResAuto(pkg.effectiveBinWidthSec ?? 10);
      case LlmExportGranularity.s10:
        return s.llmExportRes10s;
      case LlmExportGranularity.s30:
        return s.llmExportRes30s;
      case LlmExportGranularity.lapsOnly:
        return s.llmExportResLapsOnly;
    }
  }

  static Widget _metaChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFamily: 'Roboto',
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
