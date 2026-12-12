import 'dart:convert';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import '../models/media_models.dart';
import 'moviebox_client.dart';

class ProvidersService {
  static const String _dramachiBase = 'https://api.nodeobjects.com/';
  static const String _dramachiImgBase = 'https://static.nodeobjects.com/thumbnail/';
  static const String _animeWorldBase = 'https://watchanimeworld.one';
  static const String _browserUa =
      'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36';

  final MovieBoxClient movieBox = MovieBoxClient();
  final http.Client _http = http.Client();

  String _normalizeKey(String title) {
    return title
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(RegExp(r'\[[^\]]*\]'), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '')
        .trim();
  }

  /// Fetch latest & trending movies/series fast directly on device for the Home Screen.
  Future<List<MediaItem>> getLatestMovies() async {
    try {
      final items = await movieBox.getHomepage(tabId: 'all', page: 1);
      if (items.isNotEmpty) return _mergeAndDeduplicate(items);
    } catch (_) {}
    // Fallback if homepage tab endpoint fails
    try {
      final fallback = await movieBox.search('2025', page: 1, perPage: 24);
      return _mergeAndDeduplicate(fallback);
    } catch (_) {
      return [];
    }
  }

  /// Progressive multi-engine search: emits fast MovieBox results immediately (~0.5s),
  /// then merges Dramachi and WatchAnimeWorld as soon as each responds!
  Future<List<MediaItem>> searchAll(
    String query, {
    void Function(List<MediaItem> partial)? onPartial,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final collected = <MediaItem>[];
    void emit() {
      if (collected.isEmpty || onPartial == null) return;
      final merged = _rankResults(_mergeAndDeduplicate(List.from(collected)), trimmed);
      onPartial(merged);
    }

    final mbFuture = movieBox
        .search(trimmed)
        .timeout(const Duration(seconds: 7))
        .then((res) {
          collected.addAll(res);
          emit();
          return res;
        })
        .catchError((_) => <MediaItem>[]);

    final dmFuture = _searchDramachi(trimmed)
        .timeout(const Duration(seconds: 5))
        .then((res) {
          collected.addAll(res);
          emit();
          return res;
        })
        .catchError((_) => <MediaItem>[]);

    final awFuture = _searchAnimeWorld(trimmed)
        .timeout(const Duration(seconds: 5))
        .then((res) {
          collected.addAll(res);
          emit();
          return res;
        })
        .catchError((_) => <MediaItem>[]);

    await Future.wait([mbFuture, dmFuture, awFuture]);
    return _rankResults(_mergeAndDeduplicate(collected), trimmed);
  }

  List<MediaItem> _mergeAndDeduplicate(List<MediaItem> items) {
    final byKey = <String, MediaItem>{};

    for (final item in items) {
      final key = _normalizeKey(item.title);
      if (key.isEmpty) continue;

      if (!byKey.containsKey(key)) {
        final numberedSources = item.sources.isEmpty
            ? [
                MediaServerSource(
                  id: item.id,
                  provider: item.provider,
                  label: 'Server 1',
                  languages: item.languages,
                ),
              ]
            : item.sources;
        byKey[key] = item.copyWith(sources: numberedSources);
      } else {
        final existing = byKey[key]!;
        final updatedSources = List<MediaServerSource>.from(existing.sources);
        for (final src in item.sources.isEmpty
            ? [
                MediaServerSource(
                  id: item.id,
                  provider: item.provider,
                  label: 'Server ${updatedSources.length + 1}',
                  languages: item.languages,
                ),
              ]
            : item.sources) {
          if (!updatedSources.any((s) => s.provider == src.provider && s.id == src.id)) {
            updatedSources.add(
              src.copyWith(label: 'Server ${updatedSources.length + 1}'),
            );
          }
        }
        final langs = <String>{...existing.languages, ...item.languages}.toList();
        byKey[key] = existing.copyWith(
          posterUrl: existing.posterUrl.isNotEmpty ? existing.posterUrl : item.posterUrl,
          year: existing.year.isNotEmpty ? existing.year : item.year,
          rating: existing.rating.isNotEmpty ? existing.rating : item.rating,
          isSeries: existing.isSeries || item.isSeries,
          languages: langs,
          sources: updatedSources,
        );
      }
    }
    return byKey.values.toList();
  }

  List<MediaItem> _rankResults(List<MediaItem> items, String query) {
    final qLow = query.toLowerCase().trim();
    int score(MediaItem item) {
      final tLow = item.title.toLowerCase().trim();
      if (tLow == qLow) return 0;
      if (tLow.startsWith(qLow)) return 1;
      if (RegExp('\\b${RegExp.escape(qLow)}\\b').hasMatch(tLow)) return 2;
      if (tLow.contains(qLow)) return 3;
      return 4;
    }

    items.sort((a, b) {
      final sa = score(a);
      final sb = score(b);
      if (sa != sb) return sa.compareTo(sb);
      final srcDiff = b.sources.length.compareTo(a.sources.length);
      if (srcDiff != 0) return srcDiff;
      return a.title.compareTo(b.title);
    });
    return items;
  }

  Future<MediaDetails> getDetailsForSource(
    MediaServerSource source, {
    List<MediaServerSource> allSources = const [],
    String preferredLang = 'Telugu',
  }) async {
    MediaDetails details;
    switch (source.provider) {
      case 'dramachi':
        details = await _getDramachiDetails(source.id);
        break;
      case 'animeworld':
        details = await _getAnimeWorldDetails(source.id, preferredLang: preferredLang);
        break;
      default:
        details = await movieBox.getDetails(source.id, preferredLang: preferredLang);
    }

    final mergedSources = allSources.isNotEmpty ? allSources : details.sources;
    return MediaDetails(
      id: details.id,
      title: details.title,
      posterUrl: details.posterUrl,
      description: details.description,
      year: details.year,
      rating: details.rating,
      duration: details.duration,
      genres: details.genres,
      isSeries: details.isSeries,
      provider: source.provider,
      seasons: details.seasons,
      dubs: details.dubs,
      sources: mergedSources,
      activeLanguage: details.activeLanguage,
      activeServerId: source.id,
    );
  }

  Future<List<StreamOption>> getStreamsForSource(
    MediaServerSource source, {
    int season = 0,
    int episode = 0,
    EpisodeInfo? episodeInfo,
    String? language,
  }) async {
    switch (source.provider) {
      case 'dramachi':
        return _getDramachiStreams(source.id, season: season, episode: episode);
      case 'animeworld':
        return _getAnimeWorldStreams(
          episodeInfo?.url ?? source.id,
          preferredLang: language ?? 'Telugu',
        );
      default:
        return movieBox.getStreams(source.id, season: season, episode: episode);
    }
  }

  Future<List<SubtitleOption>> getCaptionsForSource(
    MediaServerSource source, {
    String resourceId = '',
    int season = 0,
    int episode = 0,
  }) async {
    if (source.provider == 'moviebox') {
      return movieBox.getCaptions(
        source.id,
        resourceId: resourceId,
        season: season,
        episode: episode,
      );
    }
    return [];
  }

  // -------------------- DRAMACHI --------------------

  Future<List<MediaItem>> _searchDramachi(String query) async {
    final uri = Uri.parse(
        '$_dramachiBase?interface=search&q=${Uri.encodeQueryComponent(query)}&filter=all&page=1');
    final resp = await _http.get(uri, headers: {'User-Agent': _browserUa}).timeout(
          const Duration(seconds: 5),
        );
    if (resp.statusCode != 200) return [];
    final decoded = jsonDecode(resp.body);
    final list = (decoded is Map ? (decoded['data'] ?? decoded['list']) : decoded) as List? ?? [];
    final items = <MediaItem>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final id = (raw['id'] ?? '').toString();
      final rawTitle = (raw['common_title'] ?? raw['title'] ?? raw['name'] ?? '').toString().trim();
      if (id.isEmpty || rawTitle.isEmpty || MovieBoxClient.isExcludedKidsOrSerial(rawTitle)) {
        continue;
      }
      final thumb = (raw['thumb'] ?? raw['thumbnail'] ?? raw['poster'] ?? '').toString().trim();
      final poster = thumb.isEmpty
          ? ''
          : (thumb.startsWith('http') ? thumb : '$_dramachiImgBase$thumb');
      final contentType = '${raw['content'] ?? raw['type'] ?? ''}'.toLowerCase();
      final isMovie = contentType == 'movie' || contentType == 'movies';
      items.add(MediaItem(
        id: 'dramachi:$id',
        title: rawTitle,
        posterUrl: poster,
        year: (raw['year'] ?? '').toString(),
        isSeries: !isMovie,
        provider: 'dramachi',
        sources: [
          MediaServerSource(
            id: 'dramachi:$id',
            provider: 'dramachi',
            label: 'Server 1',
          ),
        ],
      ));
    }
    return items;
  }

  Future<MediaDetails> _getDramachiDetails(String rawId) async {
    final id = rawId.replaceFirst('dramachi:', '');
    final uri = Uri.parse('$_dramachiBase?interface=title_v2&id=${Uri.encodeQueryComponent(id)}');
    final resp = await _http.get(uri, headers: {'User-Agent': _browserUa}).timeout(
          const Duration(seconds: 12),
        );
    if (resp.statusCode != 200) {
      throw Exception('Dramachi returned HTTP ${resp.statusCode}');
    }
    final data = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    final title = (data['title'] ?? data['name'] ?? 'Unknown').toString();
    final thumb = (data['thumbnail'] ?? data['poster'] ?? '').toString();
    final poster = thumb.isEmpty
        ? ''
        : (thumb.startsWith('http') ? thumb : '$_dramachiImgBase$thumb');

    final seasons = <SeasonInfo>[];
    final epsRaw = (data['episodes'] as List?) ?? [];
    if (epsRaw.isNotEmpty) {
      final eps = <EpisodeInfo>[];
      for (var i = 0; i < epsRaw.length; i++) {
        final e = epsRaw[i];
        if (e is! Map) continue;
        final epNum = int.tryParse('${e['episode'] ?? e['ep'] ?? i + 1}') ?? (i + 1);
        eps.add(EpisodeInfo(
          season: 1,
          episode: epNum,
          title: (e['title'] ?? 'Episode $epNum').toString(),
          id: (e['id'] ?? '').toString(),
        ));
      }
      if (eps.isNotEmpty) {
        seasons.add(SeasonInfo(number: 1, title: 'Season 1', episodes: eps));
      }
    }

    return MediaDetails(
      id: rawId,
      title: title,
      posterUrl: poster,
      description: (data['description'] ?? data['synopsis'] ?? '').toString(),
      year: (data['year'] ?? '').toString(),
      isSeries: seasons.isNotEmpty,
      provider: 'dramachi',
      seasons: seasons,
      dubs: [
        AudioDub(
          id: rawId,
          language: 'Original Audio',
          serverId: rawId,
          provider: 'dramachi',
          isCurrent: true,
        ),
      ],
      activeLanguage: 'Original Audio',
      sources: [
        MediaServerSource(
          id: rawId,
          provider: 'dramachi',
          label: 'Server 1',
        ),
      ],
    );
  }

  Future<List<StreamOption>> _getDramachiStreams(
    String rawId, {
    int season = 0,
    int episode = 0,
  }) async {
    final id = rawId.replaceFirst('dramachi:', '');
    final uri = Uri.parse(
        '$_dramachiBase?interface=play&id=${Uri.encodeQueryComponent(id)}&se=$season&ep=$episode');
    final resp = await _http.get(uri, headers: {'User-Agent': _browserUa}).timeout(
          const Duration(seconds: 12),
        );
    if (resp.statusCode != 200) return [];
    final data = jsonDecode(resp.body);
    final url = (data is Map ? (data['url'] ?? data['stream']) : null)?.toString() ?? '';
    if (url.isEmpty) return [];
    return [
      StreamOption(
        quality: 'Auto HD',
        resolution: 720,
        url: url,
        format: url.contains('.m3u8') ? 'HLS' : 'MP4',
        source: 'Dramachi Direct',
      ),
    ];
  }

  // -------------------- WATCHANIMEWORLD (Runs directly on mobile IP!) --------------------

  Future<List<MediaItem>> _searchAnimeWorld(String query) async {
    final uri = Uri.parse('$_animeWorldBase/?s=${Uri.encodeQueryComponent(query)}');
    final resp = await _http.get(uri, headers: {
      'User-Agent': _browserUa,
      'Referer': '$_animeWorldBase/',
    }).timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) return [];

    final doc = html_parser.parse(resp.body);
    final items = <MediaItem>[];
    final seen = <String>{};

    for (final article in doc.querySelectorAll('article, .post, li.TPost')) {
      final linkEl = article.querySelector('a[href]');
      if (linkEl == null) continue;
      final href = (linkEl.attributes['href'] ?? '').trim();
      if (href.isEmpty ||
          (!href.contains('/series/') && !href.contains('/movies/')) ||
          !seen.add(href)) {
        continue;
      }
      final titleEl = article.querySelector('h2, h3, .Title, .entry-title');
      final title = (titleEl?.text ?? linkEl.attributes['title'] ?? '').trim();
      if (title.isEmpty) continue;
      final imgEl = article.querySelector('img');
      var poster = imgEl?.attributes['data-src'] ??
          imgEl?.attributes['src'] ??
          imgEl?.attributes['data-lazy-src'] ??
          '';
      if (poster.startsWith('//')) poster = 'https:$poster';

      items.add(MediaItem(
        id: 'animeworld:$href',
        title: title,
        posterUrl: poster,
        isSeries: href.contains('/series/'),
        provider: 'animeworld',
        languages: const ['Telugu', 'Hindi', 'Tamil', 'Japanese'],
        sources: [
          MediaServerSource(
            id: 'animeworld:$href',
            provider: 'animeworld',
            label: 'Server 1',
            url: href,
            languages: const ['Telugu', 'Hindi', 'Tamil', 'Japanese'],
          ),
        ],
      ));
    }
    return items;
  }

  Future<MediaDetails> _getAnimeWorldDetails(
    String rawId, {
    String preferredLang = 'Telugu',
  }) async {
    final url = rawId.replaceFirst('animeworld:', '');
    final resp = await _http.get(Uri.parse(url), headers: {
      'User-Agent': _browserUa,
      'Referer': '$_animeWorldBase/',
    }).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('AnimeWorld returned HTTP ${resp.statusCode}');
    }

    final doc = html_parser.parse(resp.body);
    final title = doc.querySelector('h1.entry-title, h1')?.text.trim() ?? 'Anime';
    final desc = doc.querySelector('.description, .entry-content p')?.text.trim() ?? '';
    final imgEl = doc.querySelector('.post-thumbnail img, .Image img, figure img');
    var poster = imgEl?.attributes['data-src'] ?? imgEl?.attributes['src'] ?? '';
    if (poster.startsWith('//')) poster = 'https:$poster';

    // Detect languages from page text
    final bodyLow = resp.body.toLowerCase();
    final detectedLangs = <String>[];
    for (final lang in ['Telugu', 'Hindi', 'Tamil', 'Malayalam', 'Kannada', 'English', 'Japanese']) {
      if (bodyLow.contains(lang.toLowerCase())) detectedLangs.add(lang);
    }
    if (detectedLangs.isEmpty) detectedLangs.addAll(['Telugu', 'Hindi', 'Japanese']);

    // Extract episodes
    final episodes = <EpisodeInfo>[];
    final seenEpUrls = <String>{};
    for (final a in doc.querySelectorAll('a[href*="/episode/"]')) {
      final epUrl = (a.attributes['href'] ?? '').trim();
      if (epUrl.isEmpty || !seenEpUrls.add(epUrl)) continue;
      final label = a.text.trim();
      final match = RegExp(r'(\d+)x(\d+)').firstMatch(epUrl);
      final se = int.tryParse(match?.group(1) ?? '1') ?? 1;
      final ep = int.tryParse(match?.group(2) ?? '${episodes.length + 1}') ??
          (episodes.length + 1);
      episodes.add(EpisodeInfo(
        season: se,
        episode: ep,
        title: label.isNotEmpty ? label : 'Episode $ep',
        url: epUrl,
      ));
    }

    // Group episodes by season dynamically
    final seasonMap = <int, List<EpisodeInfo>>{};
    for (final e in episodes) {
      seasonMap.putIfAbsent(e.season, () => []).add(e);
    }
    final seasons = seasonMap.entries.map((entry) {
      entry.value.sort((a, b) => a.episode.compareTo(b.episode));
      return SeasonInfo(
        number: entry.key,
        title: 'Season ${entry.key}',
        episodes: entry.value,
      );
    }).toList()
      ..sort((a, b) => a.number.compareTo(b.number));

    final dubs = detectedLangs
        .map((l) => AudioDub(
              id: '$rawId::$l',
              language: l,
              serverId: rawId,
              provider: 'animeworld',
              isCurrent: l.toLowerCase() == preferredLang.toLowerCase(),
            ))
        .toList();

    final activeLang = dubs.any((d) => d.isCurrent) ? preferredLang : dubs.first.language;

    return MediaDetails(
      id: rawId,
      title: title,
      posterUrl: poster,
      description: desc,
      isSeries: seasons.isNotEmpty || url.contains('/series/'),
      provider: 'animeworld',
      seasons: seasons,
      dubs: dubs,
      activeLanguage: activeLang,
      sources: [
        MediaServerSource(
          id: rawId,
          provider: 'animeworld',
          label: 'Server 1',
          url: url,
          languages: detectedLangs,
        ),
      ],
    );
  }

  Future<List<StreamOption>> _getAnimeWorldStreams(
    String rawUrl, {
    String preferredLang = 'Telugu',
  }) async {
    final pageUrl = rawUrl.replaceFirst('animeworld:', '');
    final resp = await _http.get(Uri.parse(pageUrl), headers: {
      'User-Agent': _browserUa,
      'Referer': '$_animeWorldBase/',
    }).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) return [];

    final doc = html_parser.parse(resp.body);
    final streams = <StreamOption>[];
    final seen = <String>{};

    // Prioritize /dub-player/ iframes (supports Telugu/Hindi/Tamil switcher)
    for (final iframe in doc.querySelectorAll('iframe')) {
      var src = (iframe.attributes['data-src'] ?? iframe.attributes['src'] ?? '').trim();
      if (src.isEmpty) continue;
      if (src.startsWith('//')) src = 'https:$src';
      if (!seen.add(src)) continue;
      final isDubPlayer = src.contains('/dub-player/');
      streams.add(StreamOption(
        quality: isDubPlayer ? 'Multi-Audio HD' : 'Embed HD',
        resolution: 1080,
        url: src,
        format: 'EMBED',
        source: isDubPlayer ? 'AnimeWorld Dub Player' : 'AnimeWorld Server',
        language: preferredLang,
        headers: {'Referer': '$_animeWorldBase/'},
      ));
    }

    // Also sort dub-player first
    streams.sort((a, b) {
      final ad = a.url.contains('/dub-player/') ? 0 : 1;
      final bd = b.url.contains('/dub-player/') ? 0 : 1;
      return ad.compareTo(bd);
    });
    return streams;
  }
}
