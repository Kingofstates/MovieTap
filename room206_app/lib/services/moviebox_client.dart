import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../models/media_models.dart';

class MovieBoxClient {
  static const List<int> _secretBytes = [
    0xef, 0xa8, 0x91, 0x97, 0x4e, 0xec, 0xd3, 0x14,
    0x8d, 0xf6, 0x3a, 0xa6, 0x11, 0x60, 0x2d, 0xef,
    0xd1, 0x01, 0x25, 0x9b, 0xa5, 0x21, 0x02, 0x2c,
    0x57, 0xae, 0x05, 0x66, 0xbd, 0x8e,
  ];
  static const String _stockCertSha256 =
      '03d4b741632d136bc23e2de4c6adcdb7712f1980b619c183221801730bbd0410';
  static const String _buildTagSalt = 'oneroom';
  static const String streamReferer = 'https://sportslive.wine';

  static const List<String> hostPool = [
    'https://api.inmoviebox.com',
    'https://api6.aoneroom.com',
    'https://api4.aoneroom.com',
    'https://api5.aoneroom.com',
    'https://api3.aoneroom.com',
    'https://api4sg.aoneroom.com',
  ];

  static const List<String> _excludedKeywords = [
    'cocomelon',
    'peppa pig',
    'chuchu tv',
    'chuchutv',
    'baby shark',
    'little baby bum',
    'pinkfong',
    'blippi',
    'diana and roma',
    'vlad and niki',
    'super simple songs',
    'dave and ava',
    'paw patrol',
    'masha and the bear',
    'nursery rhymes',
    'kids tv',
    'preschool',
    'toddler',
    'yt kids',
    'youtube kids',
    'daily soap',
    'saas bahu',
    'star plus',
    'colors tv',
    'zee tv',
    'sony sab',
    'anupama',
    'yeh rishta',
    'kundali bhagya',
    'kumkum bhagya',
    'taarak mehta',
    'tmkoc',
    'bigg boss',
    'big boss',
    'tv serial',
  ];

  final Random _rng = Random();
  final http.Client _http = http.Client();
  late final String _userAgent;
  late final Map<String, dynamic> _clientInfo;
  late final String _spoofedIp;
  String? _token;
  int _activeHostIdx = 0;

  MovieBoxClient() {
    const androidVersions = [
      ('13', 'TKQ1.221114.001'),
      ('12', 'SKQ1.211006.001'),
      ('14', 'UKQ1.230804.001'),
    ];
    const devices = [
      ('22101316G', 'Redmi'),
      ('21121210G', 'Redmi'),
      ('M2012K11AG', 'Redmi'),
      ('M2007J20CG', 'Redmi'),
    ];
    const versionCodes = [50020117, 50020118, 50020119, 50020120, 50020121];
    final android = androidVersions[_rng.nextInt(androidVersions.length)];
    final device = devices[_rng.nextInt(devices.length)];
    final versionCode = versionCodes[_rng.nextInt(versionCodes.length)];

    _userAgent =
        'com.community.oneroom/$versionCode (Linux; U; Android ${android.$1}; en_US; ${device.$1}; Build/${android.$2}; Cronet/135.0.7012.3)';
    _clientInfo = {
      'package_name': 'com.community.oneroom',
      'version_name': '4.0.01.0813.03',
      'version_code': versionCode,
      'os': 'android',
      'os_version': android.$1,
      'install_ch': 'ps',
      'device_id': _randomHex(32),
      'install_store': 'ps',
      'gaid': _randomUuid(),
      'brand': device.$2,
      'model': device.$1,
      'system_language': 'en',
      'net': 'NETWORK_WIFI',
      'region': 'US',
      'timezone': 'Asia/Kolkata',
      'sp_code': '40401',
      'X-Play-Mode': '2',
    };
    const prefixes = [
      '103.241',
      '49.36',
      '117.195',
      '106.198',
      '122.162',
      '157.32',
    ];
    _spoofedIp =
        '${prefixes[_rng.nextInt(prefixes.length)]}.${1 + _rng.nextInt(254)}.${1 + _rng.nextInt(254)}';
  }

  String _randomHex(int len) {
    const chars = '0123456789abcdef';
    return List.generate(len, (_) => chars[_rng.nextInt(16)]).join();
  }

  String _randomUuid() =>
      '${_randomHex(8)}-${_randomHex(4)}-${_randomHex(4)}-${_randomHex(4)}-${_randomHex(12)}';

  String generateXClientBuild(int tsMs, {int? randPart}) {
    final r = randPart ?? _rng.nextInt(1000);
    final ms = (tsMs % 1000).toString().padLeft(3, '0');
    final stamp = '${tsMs ~/ 1000}${ms}000$r';
    final hash = md5
        .convert(utf8.encode('$_stockCertSha256$_buildTagSalt$stamp'))
        .toString();
    return '$stamp.$hash';
  }

  String generateXClientToken(int tsMs) {
    final tsStr = tsMs.toString();
    final rev = tsStr.split('').reversed.join();
    final h = md5.convert(utf8.encode(rev)).toString();
    return '$tsStr,$h';
  }

  String _sortedQueryString(Uri uri) {
    if (uri.queryParametersAll.isEmpty) return '';
    final keys = uri.queryParametersAll.keys.toList()..sort();
    final parts = <String>[];
    for (final k in keys) {
      for (final v in uri.queryParametersAll[k]!) {
        parts.add('$k=$v');
      }
    }
    return parts.join('&');
  }

  String generateXTrSignature({
    required String method,
    required String accept,
    required String contentType,
    required String url,
    String? body,
    required int tsMs,
  }) {
    final uri = Uri.parse(url);
    final q = _sortedQueryString(uri);
    final canonicalUrl = q.isEmpty ? uri.path : '${uri.path}?$q';

    String bodyHash = '';
    String bodyLen = '';
    if (body != null) {
      final bytes = utf8.encode(body);
      bodyLen = bytes.length.toString();
      final trunc = bytes.length > 102400 ? bytes.sublist(0, 102400) : bytes;
      bodyHash = md5.convert(trunc).toString();
    }

    final canonical =
        '${method.toUpperCase()}\n$accept\n$contentType\n$bodyLen\n$tsMs\n$bodyHash\n$canonicalUrl';
    final mac = Hmac(md5, _secretBytes).convert(utf8.encode(canonical));
    final sigB64 = base64Encode(mac.bytes);
    return '$tsMs|2|$sigB64';
  }

  Map<String, String> buildHeaders(String method, String url, {String? body}) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    const accept = 'application/json';
    const contentType = 'application/json';
    final buildTag = generateXClientBuild(ts);
    final info = Map<String, dynamic>.from(_clientInfo)
      ..['X-Client-Build'] = buildTag;

    final headers = <String, String>{
      'User-Agent': _userAgent,
      'Accept': accept,
      'Content-Type': contentType,
      'x-client-token': generateXClientToken(ts),
      'x-tr-signature': generateXTrSignature(
        method: method,
        accept: accept,
        contentType: contentType,
        url: url,
        body: body,
        tsMs: ts,
      ),
      'x-client-build': buildTag,
      'x-client-info': jsonEncode(info),
      'x-client-status': '0',
      'x-forwarded-for': _spoofedIp,
    };
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<String> ensureSession() async {
    if (_token != null && _token!.isNotEmpty) return _token!;
    final data = await _request('POST', '/wefeed-mobile-bff/user-api/visitor-login', bodyObj: {});
    final tok = (data is Map ? data['token'] : null)?.toString();
    if (tok == null || tok.isEmpty) {
      throw Exception('Failed to obtain MovieBox session token');
    }
    _token = tok;
    return tok;
  }

  Future<dynamic> _request(String method, String path, {Map<String, dynamic>? bodyObj}) async {
    final bodyStr = bodyObj != null ? jsonEncode(bodyObj) : null;
    Object? lastErr;

    for (var i = 0; i < hostPool.length; i++) {
      final idx = (_activeHostIdx + i) % hostPool.length;
      final url = '${hostPool[idx]}$path';
      final headers = buildHeaders(method, url, body: bodyStr);
      try {
        final uri = Uri.parse(url);
        final http.Response resp = method == 'POST'
            ? await _http
                .post(uri, headers: headers, body: bodyStr)
                .timeout(const Duration(seconds: 5))
            : await _http
                .get(uri, headers: headers)
                .timeout(const Duration(seconds: 5));

        if (resp.statusCode == 401 || resp.statusCode == 403) {
          _token = null;
          _activeHostIdx = (idx + 1) % hostPool.length;
          lastErr = 'HTTP ${resp.statusCode}';
          continue;
        }
        if (resp.statusCode == 429 || resp.statusCode >= 500) {
          _activeHostIdx = (idx + 1) % hostPool.length;
          lastErr = 'HTTP ${resp.statusCode}';
          continue;
        }
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          lastErr = 'HTTP ${resp.statusCode}';
          continue;
        }
        _activeHostIdx = idx;
        final decoded = jsonDecode(resp.body);
        if (decoded is Map && decoded.containsKey('data')) {
          return decoded['data'];
        }
        return decoded;
      } catch (e) {
        _activeHostIdx = (idx + 1) % hostPool.length;
        lastErr = e;
      }
    }
    throw Exception('MovieBox hosts exhausted: $lastErr');
  }

  Future<dynamic> _get(String path) async {
    await ensureSession();
    try {
      return await _request('GET', path);
    } catch (_) {
      _token = null;
      await ensureSession();
      return _request('GET', path);
    }
  }

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    await ensureSession();
    try {
      return await _request('POST', path, bodyObj: body);
    } catch (_) {
      _token = null;
      await ensureSession();
      return _request('POST', path, bodyObj: body);
    }
  }

  static bool isExcludedKidsOrSerial(String title) {
    final low = title.toLowerCase();
    return _excludedKeywords.any((kw) => low.contains(kw));
  }

  static String cleanTitle(String raw) {
    var t = raw.trim();
    while (t.startsWith('[')) {
      final idx = t.indexOf(']');
      if (idx == -1) break;
      t = t.substring(idx + 1).trim();
    }
    final openIdx = t.indexOf('[');
    if (openIdx > 0) {
      t = t.substring(0, openIdx).trim();
    }
    if (t.contains(' - ')) {
      final parts = t.split(' - ');
      final suffix = parts.last.toLowerCase();
      if (['hindi', 'tamil', 'telugu', 'kannada', 'malayalam', 'dub']
          .any((l) => suffix.contains(l))) {
        t = parts.sublist(0, parts.length - 1).join(' - ').trim();
      }
    }
    return t;
  }

  static String cleanLanguageName(String raw) {
    var val = raw.trim();
    final low = val.toLowerCase();
    if (low.startsWith('original') || low == 'orig') return 'Original Audio';
    if (low.endsWith('dub')) val = val.substring(0, val.length - 3).trim();
    const map = {
      'en': 'English',
      'hi': 'Hindi',
      'ta': 'Tamil',
      'te': 'Telugu',
      'ml': 'Malayalam',
      'kn': 'Kannada',
      'es': 'Spanish',
      'fr': 'French',
      'de': 'German',
      'it': 'Italian',
      'ja': 'Japanese',
      'ko': 'Korean',
      'zh': 'Chinese',
      'ru': 'Russian',
      'ar': 'Arabic',
      'bn': 'Bengali',
      'id': 'Indonesian',
    };
    final mapped = map[val.toLowerCase()];
    if (mapped != null) return mapped;
    if (val.isEmpty) return 'Original Audio';
    return val[0].toUpperCase() + val.substring(1);
  }

  static bool isDeprecationNoticeUrl(String url) {
    final low = url.toLowerCase();
    return low.contains('1c7de0bd3393702d9191801f15f88f8d') ||
        low.contains('9a0461bc39da389663bf3dbb17091d3f') ||
        low.contains('b164fbfb4347792950bdfbfb563d39d9') ||
        low.contains('/notice.mp4') ||
        (low.contains('macdn.aoneroom.com') && low.contains('/other/'));
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '';
    const units = ['B', 'KB', 'MB', 'GB'];
    double v = bytes.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
  }

  Future<List<MediaItem>> search(String query, {int page = 1, int perPage = 24}) async {
    final data = await _post('/wefeed-mobile-bff/subject-api/search/v2', {
      'keyword': query,
      'page': page,
      'perPage': perPage,
    });
    final items = <MediaItem>[];
    final results = (data is Map ? data['results'] : null) as List? ?? [];
    for (final group in results) {
      if (group is! Map) continue;
      final subjects = group['subjects'] as List? ?? [];
      for (final s in subjects) {
        if (s is! Map) continue;
        final item = _parseSubjectMap(s);
        if (item != null) items.add(item);
      }
    }
    return items;
  }

  Future<List<MediaItem>> getHomepage({String tabId = 'all', int page = 1}) async {
    const tabMap = {
      'all': ['2', '5', '1'],
      'movies': ['2'],
      'series': ['5'],
      'anime': ['3'],
    };
    final tabs = tabMap[tabId.toLowerCase()] ?? const ['2', '5'];
    final items = <MediaItem>[];
    final seen = <String>{};

    final responses = await Future.wait(
      tabs.map(
        (tid) => _get('/wefeed-mobile-bff/tab-operating?page=$page&tabId=$tid&version=')
            .catchError((_) => null),
      ),
    );

    for (final res in responses) {
      if (res is! Map) continue;
      final groups = (res['items'] as List?) ?? [];
      for (final g in groups) {
        if (g is! Map) continue;
        final banner = g['banner'];
        if (banner is Map) {
          for (final b in (banner['banners'] as List?) ?? []) {
            if (b is Map && b['subject'] is Map) {
              final item = _parseSubjectMap(b['subject'] as Map);
              if (item != null && seen.add(item.id)) items.add(item);
            }
          }
        }
        final custom = g['customData'];
        if (custom is Map) {
          for (final c in (custom['items'] as List?) ?? []) {
            if (c is Map && c['subject'] is Map) {
              final item = _parseSubjectMap(c['subject'] as Map);
              if (item != null && seen.add(item.id)) items.add(item);
            }
          }
        }
        final subjects = g['subjects'];
        if (subjects is List) {
          for (final s in subjects) {
            if (s is Map) {
              final item = _parseSubjectMap(s);
              if (item != null && seen.add(item.id)) items.add(item);
            }
          }
        }
      }
    }
    return items;
  }

  MediaItem? _parseSubjectMap(Map s) {
    final rawTitle = (s['title'] ?? '').toString();
    if (rawTitle.isEmpty || isExcludedKidsOrSerial(rawTitle)) return null;
    final sid = (s['subjectId'] ?? s['id'] ?? '').toString();
    if (sid.isEmpty) return null;
    final stype = int.tryParse((s['subjectType'] ?? s['stype'] ?? 1).toString()) ?? 1;
    String cover = '';
    if (s['cover'] is Map) {
      cover = (s['cover']['url'] ?? '').toString();
    } else if (s['cover'] is String) {
      cover = s['cover'] as String;
    }
    final ratingRaw = s['imdbRatingValue'] ?? s['rating'];
    final rating = ratingRaw != null
        ? (double.tryParse('$ratingRaw')?.toStringAsFixed(1) ?? '')
        : '';
    final yearRaw = (s['releaseDate'] ?? s['year'] ?? '').toString();
    final year = yearRaw.length >= 4 ? yearRaw.substring(0, 4) : yearRaw;

    return MediaItem(
      id: sid,
      title: cleanTitle(rawTitle),
      posterUrl: cover,
      year: year,
      rating: rating,
      isSeries: stype == 2,
      provider: 'moviebox',
      sources: [
        MediaServerSource(
          id: sid,
          provider: 'moviebox',
          label: 'Server 1',
        ),
      ],
    );
  }

  Future<MediaDetails> getDetails(String subjectId, {String preferredLang = 'Telugu'}) async {
    final data = await _get('/wefeed-mobile-bff/subject-api/get?subjectId=$subjectId');
    final Map<String, dynamic> subj = (data is Map && data['subject'] is Map)
        ? Map<String, dynamic>.from(data['subject'] as Map)
        : Map<String, dynamic>.from((data as Map?) ?? {});

    final stype = int.tryParse((subj['subjectType'] ?? subj['stype'] ?? 1).toString()) ?? 1;
    final currentSid = (subj['subjectId'] ?? subjectId).toString();

    // Parse seasons
    final seasons = <SeasonInfo>[];
    if (stype == 2) {
      try {
        final sData = await _get('/wefeed-mobile-bff/subject-api/season-info?subjectId=$currentSid');
        final rawSeasons = (sData is Map ? sData['seasons'] : null) as List? ?? [];
        for (final rs in rawSeasons) {
          if (rs is! Map) continue;
          final seNum = int.tryParse('${rs['se'] ?? 1}') ?? 1;
          final maxEp = int.tryParse('${rs['maxEp'] ?? 1}') ?? 1;
          final eps = List.generate(
            maxEp.clamp(1, 500),
            (i) => EpisodeInfo(
              season: seNum,
              episode: i + 1,
              title: 'Episode ${i + 1}',
            ),
          );
          seasons.add(SeasonInfo(
            number: seNum,
            title: 'Season $seNum',
            episodes: eps,
          ));
        }
      } catch (_) {}
    }

    // Parse dubs / audio languages
    final dubs = <AudioDub>[];
    final rawDubs = (subj['dubs'] as List?) ?? [];
    for (final d in rawDubs) {
      if (d is! Map) continue;
      final dId = (d['subjectId'] ?? '').toString();
      if (dId.isEmpty) continue;
      final lang = cleanLanguageName((d['lanName'] ?? d['lanCode'] ?? 'Original').toString());
      dubs.add(AudioDub(
        id: dId,
        language: lang,
        serverId: dId,
        provider: 'moviebox',
        isCurrent: dId == currentSid,
      ));
    }

    if (dubs.isEmpty) {
      final lang = cleanLanguageName((subj['language'] ?? 'Original Audio').toString());
      dubs.add(AudioDub(
        id: currentSid,
        language: lang,
        serverId: currentSid,
        provider: 'moviebox',
        isCurrent: true,
      ));
    } else if (!dubs.any((d) => d.id == currentSid)) {
      final lang = cleanLanguageName((subj['language'] ?? 'Original Audio').toString());
      dubs.insert(
        0,
        AudioDub(
          id: currentSid,
          language: lang,
          serverId: currentSid,
          provider: 'moviebox',
          isCurrent: true,
        ),
      );
    }

    // Prioritize Telugu (or user's preferred language)
    var activeIdx = dubs.indexWhere(
      (d) => d.language.toLowerCase().contains(preferredLang.toLowerCase()),
    );
    if (activeIdx == -1) {
      activeIdx = dubs.indexWhere((d) => d.language.toLowerCase().contains('telugu'));
    }
    if (activeIdx == -1) {
      activeIdx = dubs.indexWhere((d) => d.isCurrent);
    }
    if (activeIdx == -1) activeIdx = 0;

    final markedDubs = List<AudioDub>.generate(
      dubs.length,
      (i) => AudioDub(
        id: dubs[i].id,
        language: dubs[i].language,
        serverId: dubs[i].serverId,
        provider: dubs[i].provider,
        isCurrent: i == activeIdx,
      ),
    );

    String cover = '';
    if (subj['cover'] is Map) {
      cover = (subj['cover']['url'] ?? '').toString();
    } else if (subj['cover'] is String) {
      cover = subj['cover'] as String;
    }

    final ratingRaw = subj['imdbRatingValue'] ?? subj['rating'];
    final rating = ratingRaw != null ? (double.tryParse('$ratingRaw')?.toStringAsFixed(1) ?? '') : '';
    final yearRaw = (subj['releaseDate'] ?? subj['year'] ?? '').toString();
    final genresRaw = subj['genre'];
    final genres = genresRaw is String
        ? genresRaw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    return MediaDetails(
      id: currentSid,
      title: cleanTitle((subj['title'] ?? 'Unknown').toString()),
      posterUrl: cover,
      description: (subj['description'] ?? subj['intro'] ?? '').toString(),
      year: yearRaw.length >= 4 ? yearRaw.substring(0, 4) : yearRaw,
      rating: rating,
      duration: (subj['duration'] ?? '').toString(),
      genres: genres,
      isSeries: stype == 2,
      provider: 'moviebox',
      seasons: seasons,
      dubs: markedDubs,
      activeLanguage: markedDubs[activeIdx].language,
      activeServerId: markedDubs[activeIdx].id,
      sources: [
        MediaServerSource(
          id: currentSid,
          provider: 'moviebox',
          label: 'Server 1',
          languages: markedDubs.map((d) => d.language).toList(),
        ),
      ],
    );
  }

  Future<List<StreamOption>> getStreams(
    String subjectId, {
    int season = 0,
    int episode = 0,
  }) async {
    final streams = <StreamOption>[];
    final seenUrls = <String>{};

    // Source 1: subject resourceDetectors (MovieBox-TUI v0.1.28)
    try {
      final data = await _get('/wefeed-mobile-bff/subject-api/get?subjectId=$subjectId');
      final subj = (data is Map && data['subject'] is Map) ? data['subject'] as Map : (data as Map? ?? {});
      final detectors = subj['resourceDetectors'] as List? ?? [];
      for (final det in detectors) {
        if (det is! Map) continue;
        final resList = det['resolutionList'] as List? ?? [];
        if (resList.isNotEmpty) {
          for (final item in resList) {
            if (item is! Map) continue;
            final url = (item['resourceLink'] ?? item['downloadUrl'] ?? '').toString();
            if (url.isEmpty || isDeprecationNoticeUrl(url) || !seenUrls.add(url)) continue;
            final res = int.tryParse('${item['resolution'] ?? 720}'.replaceAll('p', '')) ?? 720;
            final size = int.tryParse('${item['size'] ?? 0}') ?? 0;
            streams.add(StreamOption(
              quality: '${res}p',
              resolution: res,
              url: url,
              format: 'MP4',
              sizeBytes: size,
              sizeFormatted: _formatBytes(size),
              codec: (item['codecName'] ?? 'h264').toString(),
              source: (item['uploadBy'] ?? 'MovieBox Direct').toString(),
              resourceId: (item['resourceId'] ?? '').toString(),
            ));
          }
        } else {
          final dl = (det['downloadUrl'] ?? '').toString();
          if (dl.isNotEmpty && !isDeprecationNoticeUrl(dl) && seenUrls.add(dl)) {
            final size = int.tryParse('${det['firstSize'] ?? det['size'] ?? 0}') ?? 0;
            streams.add(StreamOption(
              quality: 'Direct HD',
              resolution: 1080,
              url: dl,
              format: 'MP4',
              sizeBytes: size,
              sizeFormatted: _formatBytes(size),
              codec: (det['codecName'] ?? 'h264').toString(),
              source: (det['uploadBy'] ?? 'MovieBox Direct').toString(),
              resourceId: (det['resourceId'] ?? '').toString(),
            ));
          }
        }
      }
    } catch (_) {}

    // Source 2: resource/v2 + resource-position/v2 recovery (v0.1.27)
    try {
      final path =
          '/wefeed-mobile-bff/subject-api/resource/v2?subjectId=$subjectId&page=1&perPage=20&all=0&startPosition=1&endPosition=1&pagerMode=2&resolution=0&se=$season&epFrom=$episode&epTo=$episode&isVip=true';
      final data = await _get(path);
      final list = (data is Map ? data['list'] : null) as List? ?? [];
      for (final item in list) {
        if (item is! Map) continue;
        var link = (item['resourceLink'] ?? item['url'] ?? '').toString();
        final rid = (item['resourceId'] ?? item['id'] ?? '').toString();
        var size = int.tryParse('${item['size'] ?? 0}') ?? 0;

        if (link.isNotEmpty && isDeprecationNoticeUrl(link) && rid.isNotEmpty) {
          try {
            final recPath =
                '/wefeed-mobile-bff/subject-api/resource-position/v2?subjectId=$subjectId&resourceId=$rid&failUrl=${Uri.encodeQueryComponent(link)}&failCode=404';
            final rec = await _get(recPath);
            final recList = (rec is Map ? rec['list'] : null) as List? ?? [];
            for (final r in recList) {
              if (r is! Map) continue;
              final ru = (r['resourceLink'] ?? r['url'] ?? '').toString();
              if (ru.isNotEmpty && !isDeprecationNoticeUrl(ru)) {
                link = ru;
                size = int.tryParse('${r['size'] ?? size}') ?? size;
                break;
              }
            }
          } catch (_) {}
        }

        if (link.isNotEmpty && !isDeprecationNoticeUrl(link) && seenUrls.add(link)) {
          final res = int.tryParse('${item['resolution'] ?? 720}'.replaceAll('p', '')) ?? 720;
          streams.add(StreamOption(
            quality: '${res}p',
            resolution: res,
            url: link,
            format: 'MP4',
            sizeBytes: size,
            sizeFormatted: _formatBytes(size),
            codec: (item['codecName'] ?? 'h264').toString(),
            source: (item['uploadBy'] ?? 'MovieBox Direct').toString(),
            resourceId: rid,
          ));
        }
      }
    } catch (_) {}

    // Source 3: play-info/v2 (filter out unhosted /hls/ signed cookie targets)
    try {
      final path = (season == 0 && episode == 0)
          ? '/wefeed-mobile-bff/subject-api/play-info/v2?subjectId=$subjectId'
          : '/wefeed-mobile-bff/subject-api/play-info/v2?subjectId=$subjectId&se=$season&ep=$episode';
      final pinfo = await _get(path);
      final pStreams = (pinfo is Map ? pinfo['streams'] : null) as List? ?? [];
      for (final s in pStreams) {
        if (s is! Map) continue;
        final url = (s['url'] ?? '').toString();
        if (url.isEmpty || !seenUrls.add(url)) continue;
        final signCookie = (s['signCookie'] ?? '').toString();
        if (url.toLowerCase().contains('/hls/')) continue;

        final resStr = (s['resolutions'] ?? '720').toString();
        final res = int.tryParse(resStr.split(',').first.replaceAll('p', '')) ?? 720;
        final size = int.tryParse('${s['size'] ?? 0}') ?? 0;
        final format = (s['format'] ?? 'MP4').toString().toUpperCase();
        final headers = <String, String>{};
        if (format != 'MP4') {
          headers['Referer'] = streamReferer;
        }
        if (signCookie.isNotEmpty) {
          headers['Cookie'] = signCookie;
        }

        streams.add(StreamOption(
          quality: '${res}p',
          resolution: res,
          url: url,
          format: format,
          sizeBytes: size,
          sizeFormatted: _formatBytes(size),
          codec: (s['codecName'] ?? 'h264').toString(),
          source: 'MovieBox Stream',
          resourceId: (s['id'] ?? '').toString(),
          headers: headers,
        ));
      }
    } catch (_) {}

    // Sort: MP4 > DASH, H.264 > HEVC, highest resolution first
    streams.sort((a, b) {
      final mp4A = a.format == 'MP4' ? 1 : 0;
      final mp4B = b.format == 'MP4' ? 1 : 0;
      if (mp4A != mp4B) return mp4B.compareTo(mp4A);
      final h264A = a.isH264 ? 1 : 0;
      final h264B = b.isH264 ? 1 : 0;
      if (h264A != h264B) return h264B.compareTo(h264A);
      return b.resolution.compareTo(a.resolution);
    });

    // Deduplicate same resolution + format + codec family
    final unique = <StreamOption>[];
    final seenKey = <String>{};
    for (final s in streams) {
      final key = '${s.resolution}_${s.format}_${s.isH264 ? "h264" : "hevc"}';
      if (seenKey.add(key)) unique.add(s);
    }
    return unique;
  }

  /// Fetch subtitles/captions with sibling resource_id fallback (MovieBox-TUI v0.1.30 #236)
  Future<List<SubtitleOption>> getCaptions(
    String subjectId, {
    String resourceId = '',
    int season = 0,
    int episode = 0,
  }) async {
    final candidates = <String>[];
    if (resourceId.isNotEmpty) candidates.add(resourceId);
    try {
      final streams = await getStreams(subjectId, season: season, episode: episode);
      for (final s in streams) {
        if (s.resourceId.isNotEmpty && !candidates.contains(s.resourceId)) {
          candidates.add(s.resourceId);
        }
      }
    } catch (_) {}

    for (final rid in candidates) {
      try {
        final res = await _get(
            '/wefeed-mobile-bff/subject-api/get-ext-captions?subjectId=$subjectId&resourceId=$rid');
        final captions = (res is Map ? (res['extCaptions'] ?? res['list']) : null) as List? ?? [];
        final results = <SubtitleOption>[];
        final seenLangs = <String>{};
        for (final c in captions) {
          if (c is! Map) continue;
          final url = (c['url'] ?? '').toString();
          if (url.isEmpty || url.contains('aa348f2541d13ffe')) continue;
          final lang = (c['lanName'] ?? c['lan'] ?? 'Unknown').toString();
          if (!seenLangs.add(lang.toLowerCase())) continue;
          results.add(SubtitleOption(
            id: (c['id'] ?? '').toString(),
            language: lang,
            code: (c['lan'] ?? 'en').toString(),
            url: url,
          ));
        }
        if (results.isNotEmpty) {
          results.sort((a, b) {
            final aEn = a.language.toLowerCase() == 'english' ? 0 : 1;
            final bEn = b.language.toLowerCase() == 'english' ? 0 : 1;
            if (aEn != bEn) return aEn.compareTo(bEn);
            return a.language.compareTo(b.language);
          });
          return results;
        }
      } catch (_) {}
    }
    return [];
  }
}
