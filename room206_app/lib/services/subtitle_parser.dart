import 'package:http/http.dart' as http;
import '../models/media_models.dart';

class SubtitleParser {
  static Future<List<SubtitleCue>> fetchAndParse(String url) async {
    if (url.trim().isEmpty) return [];
    final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) return [];
    return parse(resp.body);
  }

  static List<SubtitleCue> parse(String content) {
    final normalized = content
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceFirst(RegExp(r'^WEBVTT[^\n]*\n+'), '');

    final blocks = normalized.split(RegExp(r'\n{2,}'));
    final cues = <SubtitleCue>[];
    String? lastKey;

    for (final rawBlock in blocks) {
      final lines = rawBlock.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
      if (lines.length < 2) continue;

      final timingIdx = lines.indexWhere((l) => l.contains('-->'));
      if (timingIdx == -1) continue;

      final timingParts = lines[timingIdx].split('-->');
      if (timingParts.length != 2) continue;

      final start = _parseTimestamp(timingParts[0].trim());
      final end = _parseTimestamp(timingParts[1].trim().split(' ').first);
      if (start == null || end == null || end <= start) continue;

      final textLines = lines
          .sublist(timingIdx + 1)
          .map((l) => l.replaceAll(RegExp(r'<[^>]+>'), '').trim())
          .where((l) => l.isNotEmpty)
          .toList();

      if (textLines.isEmpty) continue;

      // Deduplicate identical consecutive lines inside the same cue
      final dedupedLines = <String>[];
      for (final line in textLines) {
        if (dedupedLines.isEmpty || dedupedLines.last != line) {
          dedupedLines.add(line);
        }
      }
      final text = dedupedLines.join('\n');
      final key = '${start.inMilliseconds}|$text';
      if (key == lastKey) continue;
      lastKey = key;

      cues.add(SubtitleCue(start: start, end: end, text: text));
    }
    return cues;
  }

  static Duration? _parseTimestamp(String raw) {
    final match = RegExp(r'(?:(\d{1,2}):)?(\d{1,2}):(\d{1,2})[.,](\d{1,3})').firstMatch(raw);
    if (match == null) return null;
    final h = int.tryParse(match.group(1) ?? '0') ?? 0;
    final m = int.tryParse(match.group(2) ?? '0') ?? 0;
    final s = int.tryParse(match.group(3) ?? '0') ?? 0;
    final msStr = (match.group(4) ?? '0').padRight(3, '0').substring(0, 3);
    final ms = int.tryParse(msStr) ?? 0;
    return Duration(hours: h, minutes: m, seconds: s, milliseconds: ms);
  }

  static String? cueAt(List<SubtitleCue> cues, Duration pos) {
    for (final c in cues) {
      if (pos >= c.start && pos <= c.end) return c.text;
      if (c.start > pos) break;
    }
    return null;
  }
}
