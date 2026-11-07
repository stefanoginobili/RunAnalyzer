import 'storage_adapter_stub.dart'
    if (dart.library.html) 'storage_adapter_web.dart';

abstract class StorageAdapter {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);

  static StorageAdapter create() => getStorageAdapter();
}
