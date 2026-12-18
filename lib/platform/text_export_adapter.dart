import 'text_export_adapter_stub.dart'
    if (dart.library.html) 'text_export_adapter_web.dart';

abstract class TextExportAdapter {
  /// Copies [text] synchronously within a user gesture. Returns `false` if
  /// browser security (Safari / non-HTTPS) blocks clipboard writes so the UI
  /// can open the manual-copy Preview fallback cleanly.
  Future<bool> copyTextToClipboard(String text);

  /// Triggers a UTF-8 client-side file download named [fileName].
  Future<bool> downloadTextFile({
    required String fileName,
    required String content,
  });

  static TextExportAdapter create() => getTextExportAdapter();
}
