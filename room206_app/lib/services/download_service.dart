import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'native_bridge.dart';

class DownloadService {
  static String sanitizeFileName(String name) {
    return name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Future<void> _ensurePermissions() async {
    if (!Platform.isAndroid) return;
    try {
      await [
        Permission.storage,
        Permission.videos,
      ].request();
    } catch (_) {}
  }

  /// Downloads a direct video stream (and optional subtitle) into Downloads/Room 206/.
  static Future<String> downloadVideo({
    required String url,
    required String title,
    String qualityLabel = '',
    String languageLabel = '',
    String? subtitleUrl,
    String? subtitleExt = 'srt',
    Map<String, String> headers = const {},
    void Function(double progress, String status)? onProgress,
  }) async {
    await _ensurePermissions();
    final dirPath = await NativeBridge.getDownloadsDir();
    if (dirPath == null || dirPath.isEmpty) {
      throw Exception('Could not access Downloads/Room 206 folder');
    }

    final baseName = sanitizeFileName(
      [title, languageLabel, qualityLabel]
          .where((p) => p.trim().isNotEmpty)
          .join(' - '),
    );
    final ext = url.toLowerCase().contains('.mkv') ? 'mkv' : 'mp4';
    final outFile = File('$dirPath/$baseName.$ext');

    onProgress?.call(0.0, 'Connecting...');
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers.addAll(headers);
      final streamed = await client.send(req);
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw Exception('Server returned HTTP ${streamed.statusCode}');
      }

      final total = streamed.contentLength ?? 0;
      var received = 0;
      final sink = outFile.openWrite();

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          final pct = (received / total).clamp(0.0, 1.0);
          onProgress?.call(
            pct,
            '${(pct * 100).toStringAsFixed(0)}% downloaded',
          );
        } else {
          final mb = (received / (1024 * 1024)).toStringAsFixed(1);
          onProgress?.call(0.0, '$mb MB downloaded');
        }
      }
      await sink.flush();
      await sink.close();

      await NativeBridge.scanFile(outFile.path);

      // Optional separate subtitle file if requested
      if (subtitleUrl != null && subtitleUrl.isNotEmpty) {
        try {
          onProgress?.call(1.0, 'Saving subtitles...');
          final subResp = await client.get(Uri.parse(subtitleUrl));
          if (subResp.statusCode == 200) {
            final subFile = File('$dirPath/$baseName.${subtitleExt ?? 'srt'}');
            await subFile.writeAsBytes(subResp.bodyBytes);
            await NativeBridge.scanFile(subFile.path);
          }
        } catch (_) {}
      }

      onProgress?.call(1.0, 'Saved to Downloads/Room 206');
      return outFile.path;
    } finally {
      client.close();
    }
  }
}
