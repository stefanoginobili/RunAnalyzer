import 'file_picker_adapter.dart';

class StubFilePickerAdapter implements FilePickerAdapter {
  @override
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  }) async {
    return null;
  }
}

FilePickerAdapter getFilePickerAdapter() => StubFilePickerAdapter();
