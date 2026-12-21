import 'dart:typed_data';

import 'file_picker_adapter_stub.dart'
    if (dart.library.html) 'file_picker_adapter_web.dart';

class PickedActivityFile {
  final String name;
  final Uint8List bytes;

  const PickedActivityFile({
    required this.name,
    required this.bytes,
  });
}

abstract class FilePickerAdapter {
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  });

  static FilePickerAdapter create() => getFilePickerAdapter();
}
