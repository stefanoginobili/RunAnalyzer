import 'text_export_adapter.dart';

class StubTextExportAdapter implements TextExportAdapter {
  bool shouldCopySucceed;
  bool shouldDownloadSucceed;

  String? lastCopiedText;
  String? lastDownloadedFileName;
  String? lastDownloadedContent;
  int copyCallCount = 0;
  int downloadCallCount = 0;

  StubTextExportAdapter({
    this.shouldCopySucceed = true,
    this.shouldDownloadSucceed = true,
  });

  @override
  Future<bool> copyTextToClipboard(String text) async {
    copyCallCount++;
    lastCopiedText = text;
    return shouldCopySucceed;
  }

  @override
  Future<bool> downloadTextFile({
    required String fileName,
    required String content,
  }) async {
    downloadCallCount++;
    lastDownloadedFileName = fileName;
    lastDownloadedContent = content;
    return shouldDownloadSucceed;
  }
}

TextExportAdapter getTextExportAdapter() => StubTextExportAdapter();
