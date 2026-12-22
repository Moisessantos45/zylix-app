import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:zylix/config/service/native_channel.dart';

/// Servicio para operaciones del sistema operativo, preferencias, caché y
/// notificaciones nativas.
class AppSystemService {
  static final AppSystemService instance = AppSystemService();

  final MethodChannel _channel;

  AppSystemService({MethodChannel? channel})
    : _channel = channel ?? NativeChannel.channel;

  Future<bool> setExecutable(String path) async {
    return await _channel.invokeMethod<bool>('setExecutable', {'path': path}) ??
        false;
  }

  Future<void> installApk(String filePath) async {
    await _channel.invokeMethod('installApk', {'filePath': filePath});
  }

  Future<Map<String, dynamic>?> getAppVersion() async {
    try {
      final result = await _channel.invokeMethod('getAppVersion');
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return null;
    } on PlatformException catch (e) {
      debugPrint('Error getting app version: $e');
      return null;
    }
  }

  Future<void> restartApp() async {
    try {
      await _channel.invokeMethod('restartApp');
    } catch (e) {
      debugPrint('Error restarting app: $e');
    }
  }

  Future<void> clearCache() async {
    try {
      await _channel.invokeMethod('clearCache');
    } catch (e) {
      debugPrint('Error clearing cache: $e');
    }
  }

  Future<bool> saveKeyValue(String key, bool value) async {
    try {
      await _channel.invokeMethod('saveKeyValue', {'key': key, 'value': value});
      return true;
    } catch (e) {
      debugPrint('Error saving key-value: $e');
      return false;
    }
  }

  Future<bool> getKeyValue(String key) async {
    try {
      final result = await _channel.invokeMethod<bool>('getKeyValue', {
        'key': key,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('Error getting key-value: $e');
      return false;
    }
  }

  Future<bool> saveKeyValueInt(String key, int value) async {
    try {
      await _channel.invokeMethod('saveKeyValueInt', {
        'key': key,
        'value': value,
      });
      return true;
    } catch (e) {
      debugPrint('Error saving key-value-int: $e');
      return false;
    }
  }

  Future<int> getKeyValueInt(String key) async {
    try {
      final result = await _channel.invokeMethod<int>('getKeyValueInt', {
        'key': key,
      });
      return result ?? 0;
    } catch (e) {
      debugPrint('Error getting key-value-int: $e');
      return 0;
    }
  }

  Future<void> showNotification(
    String title,
    String message,
    String channelId,
  ) async {
    try {
      await _channel.invokeMethod('showNotification', {
        'title': title,
        'message': message,
        'channelId': channelId,
      });
    } catch (e) {
      debugPrint('Error showing notification: $e');
    }
  }
}
