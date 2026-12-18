import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'text_export_adapter.dart';

class WebTextExportAdapter implements TextExportAdapter {
  @override
  Future<bool> copyTextToClipboard(String text) async {
    final clipboard = html.window.navigator.clipboard;
    final isSecure = html.window.isSecureContext ?? false;
    if (isSecure && clipboard != null) {
      try {
        // Invoked synchronously prior to any await to preserve Safari user gesture
        await clipboard.writeText(text);
        return true;
      } catch (_) {
        // Fall through to legacy execCommand('copy') fallback
      }
    }
    return _legacyExecCommandCopy(text);
  }

  bool _legacyExecCommandCopy(String text) {
    final textArea = html.TextAreaElement()
      ..value = text
      ..readOnly = true
      ..style.position = 'fixed'
      ..style.top = '0'
      ..style.left = '0'
      ..style.opacity = '0'
      ..style.pointerEvents = 'none';
    try {
      html.document.body?.append(textArea);
      textArea.focus();
      textArea.select();
      textArea.setSelectionRange(0, text.length);
      return html.document.execCommand('copy');
    } catch (_) {
      return false;
    } finally {
      try {
        textArea.remove();
      } catch (_) {}
    }
  }

  @override
  Future<bool> downloadTextFile({
    required String fileName,
    required String content,
  }) async {
    try {
      final blob = html.Blob([content], 'text/plain;charset=utf-8');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..download = fileName
        ..style.display = 'none';
      html.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
      Future<void>.delayed(const Duration(seconds: 2), () {
        try {
          html.Url.revokeObjectUrl(url);
        } catch (_) {}
      });
      return true;
    } catch (_) {
      return false;
    }
  }
}

TextExportAdapter getTextExportAdapter() => WebTextExportAdapter();
