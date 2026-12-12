import 'package:flutter_test/flutter_test.dart';
import 'package:room206_app/services/moviebox_client.dart';
import 'package:room206_app/services/subtitle_parser.dart';

void main() {
  group('MovieBoxClient crypto & helpers', () {
    test('generateXClientBuild produces stamp.md5 format', () {
      final client = MovieBoxClient();
      final tag = client.generateXClientBuild(1730000000123, randPart: 42);
      expect(tag, matches(RegExp(r'^\d{10}\d{3}00042\.[0-9a-f]{32}$')));
    });

    test('generateXClientToken produces ts,md5 format', () {
      final client = MovieBoxClient();
      final tok = client.generateXClientToken(1730000000123);
      expect(tok, matches(RegExp(r'^1730000000123,[0-9a-f]{32}$')));
    });

    test('generateXTrSignature produces ts|2|base64 format', () {
      final client = MovieBoxClient();
      final sig = client.generateXTrSignature(
        method: 'GET',
        accept: 'application/json',
        contentType: 'application/json',
        url: 'https://api6.aoneroom.com/wefeed-mobile-bff/subject-api/get?b=2&a=1',
        tsMs: 1730000000123,
      );
      expect(sig, startsWith('1730000000123|2|'));
    });

    test('isExcludedKidsOrSerial filters toddler shows and daily soaps only', () {
      expect(MovieBoxClient.isExcludedKidsOrSerial('Cocomelon Nursery Rhymes'), isTrue);
      expect(MovieBoxClient.isExcludedKidsOrSerial('Anupama Daily Soap'), isTrue);
      expect(MovieBoxClient.isExcludedKidsOrSerial('Doraemon'), isFalse);
      expect(MovieBoxClient.isExcludedKidsOrSerial('Avengers Endgame'), isFalse);
    });
  });

  group('SubtitleParser', () {
    test('parses SRT and deduplicates duplicate lines', () {
      const srt = '''
1
00:00:01,000 --> 00:00:03,000
Hello world
Hello world

2
00:00:04,000 --> 00:00:06,500
Welcome to Room 206
''';
      final cues = SubtitleParser.parse(srt);
      expect(cues.length, 2);
      expect(cues.first.text, 'Hello world');
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 2)), 'Hello world');
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 5)), 'Welcome to Room 206');
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 10)), isNull);
    });
  });
}
