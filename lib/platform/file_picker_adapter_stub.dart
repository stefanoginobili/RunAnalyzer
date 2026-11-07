import 'file_picker_adapter.dart';

class StubFilePickerAdapter implements FilePickerAdapter {
  @override
  Future<PickedActivityFile?> pickActivityFile() async {
    return null;
  }
}

FilePickerAdapter getFilePickerAdapter() => StubFilePickerAdapter();
