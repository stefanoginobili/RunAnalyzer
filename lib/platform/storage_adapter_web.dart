// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'storage_adapter.dart';

class WebLocalStorageAdapter implements StorageAdapter {
  @override
  Future<String?> getString(String key) async {
    return html.window.localStorage[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    html.window.localStorage[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    html.window.localStorage.remove(key);
  }
}

StorageAdapter getStorageAdapter() => WebLocalStorageAdapter();
