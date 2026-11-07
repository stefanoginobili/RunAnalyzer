import 'storage_adapter.dart';

class InMemoryStorageAdapter implements StorageAdapter {
  final Map<String, String> _data = {};

  @override
  Future<String?> getString(String key) async {
    return _data[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }
}

StorageAdapter getStorageAdapter() => InMemoryStorageAdapter();
