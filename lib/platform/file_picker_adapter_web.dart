import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';
import 'file_picker_adapter.dart';

class WebFilePickerAdapter implements FilePickerAdapter {
  @override
  Future<PickedActivityFile?> pickActivityFile() {
    final completer = Completer<PickedActivityFile?>();
    final uploadInput = html.FileUploadInputElement();
    uploadInput.accept = '.fit,.tcx,.zip';
    uploadInput.style.display = 'none';
    html.document.body?.append(uploadInput);

    void cleanup() {
      try {
        uploadInput.remove();
      } catch (_) {}
    }

    uploadInput.onChange.listen((e) {
      final files = uploadInput.files;
      if (files == null || files.isEmpty) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files[0];
      final reader = html.FileReader();

      reader.onLoadEnd.listen((e) {
        cleanup();
        final result = reader.result;
        Uint8List? bytes;
        if (result is Uint8List) {
          bytes = result;
        } else if (result is ByteBuffer) {
          bytes = Uint8List.view(result);
        } else if (result is List<int>) {
          bytes = Uint8List.fromList(result);
        }

        if (bytes != null && !completer.isCompleted) {
          completer.complete(PickedActivityFile(name: file.name, bytes: bytes));
        } else if (!completer.isCompleted) {
          completer.complete(null);
        }
      });

      reader.onError.listen((e) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
      });

      reader.readAsArrayBuffer(file);
    });

    uploadInput.click();
    return completer.future.whenComplete(cleanup);
  }
}

FilePickerAdapter getFilePickerAdapter() => WebFilePickerAdapter();
