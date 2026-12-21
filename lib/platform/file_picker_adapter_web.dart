import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';
import 'file_picker_adapter.dart';

class WebFilePickerAdapter implements FilePickerAdapter {
  static const html.EventStreamProvider<html.Event> _cancelEvent =
      html.EventStreamProvider<html.Event>('cancel');

  @override
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  }) {
    final completer = Completer<PickedActivityFile?>();
    final uploadInput = html.FileUploadInputElement();
    uploadInput.accept = '.fit,.tcx,.zip';
    uploadInput.style.display = 'none';
    html.document.body?.append(uploadInput);

    StreamSubscription<html.Event>? changeSub;
    StreamSubscription<html.Event>? cancelSub;

    void cleanup() {
      changeSub?.cancel();
      cancelSub?.cancel();
      try {
        uploadInput.remove();
      } catch (_) {}
    }

    cancelSub = _cancelEvent.forElement(uploadInput).listen((_) {
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
    });

    changeSub = uploadInput.onChange.listen((_) {
      final files = uploadInput.files;
      if (files == null || files.isEmpty) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files[0];
      onFileSelected?.call(file.name);
      final reader = html.FileReader();

      reader.onLoadEnd.listen((_) {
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

      reader.onError.listen((_) {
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
