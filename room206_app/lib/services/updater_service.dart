import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import '../models/media_models.dart';

class UpdaterService {
  static const String repoOwner = 'Kingofstates';
  static const String repoName = 'MovieTap';
  static const String repoUrl = 'https://github.com/$repoOwner/$repoName';

  Future<String> getCurrentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return '1.0.0';
    }
  }

  /// Checks GitHub Releases (latest) for a newer version of Room 206.
  Future<UpdateInfo> checkForUpdates() async {
    final current = await getCurrentVersion();
    try {
      final uri = Uri.parse(
          'https://api.github.com/repos/$repoOwner/$repoName/releases/latest');
      final resp = await http.get(uri, headers: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Room206-Android-App/$current',
      }).timeout(const Duration(seconds: 12));

      if (resp.statusCode == 200) {
        final data = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
        final rawTag = (data['tag_name'] ?? current).toString();
        final latest = rawTag.replaceFirst(RegExp(r'^[vV]'), '').trim();
        final notes = (data['body'] ?? 'Performance improvements and bug fixes.').toString();
        final htmlUrl = (data['html_url'] ?? '$repoUrl/releases').toString();

        String? apkUrl;
        final assets = (data['assets'] as List?) ?? [];
        for (final asset in assets) {
          if (asset is! Map) continue;
          final name = (asset['name'] ?? '').toString().toLowerCase();
          if (name.endsWith('.apk')) {
            apkUrl = (asset['browser_download_url'] ?? '').toString();
            break;
          }
        }

        final newer = _isNewerVersion(latest, current);
        return UpdateInfo(
          hasUpdate: newer,
          currentVersion: current,
          latestVersion: latest,
          releaseNotes: notes,
          releaseUrl: htmlUrl,
          apkDownloadUrl: apkUrl,
          message: newer
              ? 'Update available: v$latest (you have v$current)'
              : 'Room 206 is up to date (v$current)',
        );
      }

      if (resp.statusCode == 404) {
        // No releases published yet -> app is up to date
        return UpdateInfo(
          hasUpdate: false,
          currentVersion: current,
          latestVersion: current,
          releaseNotes: '',
          releaseUrl: repoUrl,
          message: 'Room 206 is up to date (v$current)',
        );
      }

      return UpdateInfo(
        hasUpdate: false,
        currentVersion: current,
        latestVersion: current,
        releaseNotes: '',
        releaseUrl: repoUrl,
        message: 'Could not reach GitHub (HTTP ${resp.statusCode}). Try again later.',
      );
    } catch (e) {
      return UpdateInfo(
        hasUpdate: false,
        currentVersion: current,
        latestVersion: current,
        releaseNotes: '',
        releaseUrl: repoUrl,
        message: 'Update check failed. Check your internet connection.',
      );
    }
  }

  bool _isNewerVersion(String latest, String current) {
    final lParts = latest.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final cParts = current.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final len = lParts.length > cParts.length ? lParts.length : cParts.length;
    for (var i = 0; i < len; i++) {
      final lv = i < lParts.length ? lParts[i] : 0;
      final cv = i < cParts.length ? cParts[i] : 0;
      if (lv > cv) return true;
      if (lv < cv) return false;
    }
    return false;
  }
}
