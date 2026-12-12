import 'dart:io';
import 'package:flutter/services.dart';
import '../models/media_models.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.room206.app/native');
  static void Function(bool isInPip)? onPipChanged;

  static void init() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPipChanged') {
        final active = call.arguments == true;
        onPipChanged?.call(active);
      }
    });
  }

  static Future<void> setVideoPlaying(bool playing) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('setVideoPlaying', {'playing': playing});
    } catch (_) {}
  }

  static Future<bool> enterPip({int width = 16, int height = 9}) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('enterPip', {
        'width': width,
        'height': height,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isAppInstalled(String packageName) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('isAppInstalled', {
        'package': packageName,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// target: 'vlc', 'playit', or 'chooser'
  static Future<bool> launchExternalPlayer({
    required String url,
    required String title,
    String? subtitleUrl,
    required String target,
    Map<String, String> headers = const {},
    int positionMs = 0,
    bool isLocal = false,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('launchExternalPlayer', {
        'url': url,
        'title': title,
        'subtitleUrl': subtitleUrl,
        'target': target,
        'headers': headers,
        'positionMs': positionMs,
        'isLocal': isLocal,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> castMedia({
    required String url,
    required String title,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('castMedia', {
        'url': url,
        'title': title,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> getDownloadsDir() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getDownloadsDir');
    } catch (_) {
      return null;
    }
  }

  static Future<void> scanFile(String path) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('scanFile', {'path': path});
    } catch (_) {}
  }

  static Future<List<DownloadedMovie>> listDownloadedFiles() async {
    if (!Platform.isAndroid) return [];
    try {
      final raw = await _channel.invokeListMethod<dynamic>('listDownloadedFiles');
      if (raw == null) return [];
      return raw.map((item) {
        final m = Map<String, dynamic>.from(item as Map);
        return DownloadedMovie(
          name: m['name'] as String? ?? 'Unknown',
          fileName: m['fileName'] as String? ?? '',
          path: m['path'] as String? ?? '',
          sizeBytes: (m['size'] as num?)?.toInt() ?? 0,
          modifiedMs: (m['modifiedMs'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> installApk(String path) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}
