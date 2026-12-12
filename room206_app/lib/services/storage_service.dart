import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/media_models.dart';

class StorageService {
  static const _kSearchHistory = 'room206_search_history';
  static const _kProgressMap = 'room206_playback_progress';
  static const _kPreferredLang = 'room206_preferred_language';
  static const _kLastWedCheck = 'room206_last_wednesday_check';
  static const _kAutoUpdateWed = 'room206_auto_update_wednesday';

  static const int maxSearchHistory = 7;

  Future<List<String>> getSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kSearchHistory) ?? const [];
  }

  Future<void> addSearchQuery(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = List<String>.from(prefs.getStringList(_kSearchHistory) ?? []);
    current.removeWhere((q) => q.toLowerCase() == clean.toLowerCase());
    current.insert(0, clean);
    if (current.length > maxSearchHistory) {
      current.removeRange(maxSearchHistory, current.length);
    }
    await prefs.setStringList(_kSearchHistory, current);
  }

  Future<void> clearSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSearchHistory);
  }

  Future<String> getPreferredLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kPreferredLang) ?? 'Telugu';
  }

  Future<void> setPreferredLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPreferredLang, lang);
  }

  Future<void> saveProgress({
    required String key,
    required String title,
    required int positionMs,
    required int durationMs,
  }) async {
    if (key.isEmpty || positionMs < 3000) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kProgressMap);
    final map = raw != null
        ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
        : <String, dynamic>{};

    // If user finished >= 95% of video, clear resume marker
    if (durationMs > 0 && positionMs >= (durationMs * 0.95).toInt()) {
      map.remove(key);
    } else {
      map[key] = PlaybackProgress(
        key: key,
        title: title,
        positionMs: positionMs,
        durationMs: durationMs,
        updatedMs: DateTime.now().millisecondsSinceEpoch,
      ).toJson();
    }
    await prefs.setString(_kProgressMap, jsonEncode(map));
  }

  Future<PlaybackProgress?> getProgress(String key) async {
    if (key.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kProgressMap);
    if (raw == null) return null;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final entry = map[key];
      if (entry is Map) {
        return PlaybackProgress.fromJson(Map<String, dynamic>.from(entry));
      }
    } catch (_) {}
    return null;
  }

  Future<bool> isAutoUpdateEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kAutoUpdateWed) ?? true;
  }

  Future<void> setAutoUpdateEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoUpdateWed, enabled);
  }

  Future<bool> shouldRunWednesdayCheck() async {
    final enabled = await isAutoUpdateEnabled();
    if (!enabled) return false;
    final now = DateTime.now();
    if (now.weekday != DateTime.wednesday) return false;
    final ymd =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getString(_kLastWedCheck);
    return last != ymd;
  }

  Future<void> markWednesdayChecked() async {
    final now = DateTime.now();
    final ymd =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastWedCheck, ymd);
  }

  Future<String?> getLastWednesdayCheckDate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastWedCheck);
  }
}
