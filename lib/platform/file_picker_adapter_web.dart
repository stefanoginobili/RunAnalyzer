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
    uploadInput.accept = '.fit,.zip';
    uploadInput.style.display = 'none';
    html.document.body?.append(uploadInput);

    uploadInput.onChange.listen((e) {
      final files = uploadInput.files;
      if (files == null || files.isEmpty) {
        uploadInput.remove();
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files[0];
      final reader = html.FileReader();

      reader.onLoadEnd.listen((e) {
        uploadInput.remove();
        final result = reader.result;
        if (result is Uint8List) {
          if (!completer.isCompleted) {
            completer.complete(PickedActivityFile(name: file.name, bytes: result));
          }
        } else if (result is ByteBuffer) {
          if (!completer.isCompleted) {
            completer.complete(PickedActivityFile(name: file.name, bytes: Uint8List.view(result)));
          }
        } else if (result is List<int>) {
          if (!completer.isCompleted) {
            completer.complete(PickedActivityFile(name: file.name, bytes: Uint8List.fromList(result)));
          }
        } else {
          if (!completer.isCompleted) completer.complete(null);
        }
      });

      reader.onError.listen((e) {
        uploadInput.remove();
        if (!completer.isCompleted) completer.complete(null);
      });

      reader.readAsArrayBuffer(file);
    });

    uploadInput.click();
    return completer.future;
  }
}

FilePickerAdapter getFilePickerAdapter() => WebFilePickerAdapter();
