class MediaServerSource {
  final String id;
  final String provider; // 'moviebox', 'dramachi', 'animeworld'
  final String label; // 'Server 1', 'Server 2', ...
  final String? url;
  final List<String> languages;

  const MediaServerSource({
    required this.id,
    required this.provider,
    required this.label,
    this.url,
    this.languages = const [],
  });

  MediaServerSource copyWith({
    String? id,
    String? provider,
    String? label,
    String? url,
    List<String>? languages,
  }) {
    return MediaServerSource(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      label: label ?? this.label,
      url: url ?? this.url,
      languages: languages ?? this.languages,
    );
  }
}

class MediaItem {
  final String id;
  final String title;
  final String posterUrl;
  final String year;
  final String rating;
  final bool isSeries;
  final String provider;
  final List<String> languages;
  final List<MediaServerSource> sources;

  const MediaItem({
    required this.id,
    required this.title,
    this.posterUrl = '',
    this.year = '',
    this.rating = '',
    this.isSeries = false,
    this.provider = 'moviebox',
    this.languages = const [],
    this.sources = const [],
  });

  MediaItem copyWith({
    String? id,
    String? title,
    String? posterUrl,
    String? year,
    String? rating,
    bool? isSeries,
    String? provider,
    List<String>? languages,
    List<MediaServerSource>? sources,
  }) {
    return MediaItem(
      id: id ?? this.id,
      title: title ?? this.title,
      posterUrl: posterUrl ?? this.posterUrl,
      year: year ?? this.year,
      rating: rating ?? this.rating,
      isSeries: isSeries ?? this.isSeries,
      provider: provider ?? this.provider,
      languages: languages ?? this.languages,
      sources: sources ?? this.sources,
    );
  }
}

class AudioDub {
  final String id;
  final String language;
  final String? serverId;
  final String? provider;
  final bool isCurrent;

  const AudioDub({
    required this.id,
    required this.language,
    this.serverId,
    this.provider,
    this.isCurrent = false,
  });
}

class EpisodeInfo {
  final int season;
  final int episode;
  final String title;
  final String? id;
  final String? url;

  const EpisodeInfo({
    required this.season,
    required this.episode,
    required this.title,
    this.id,
    this.url,
  });
}

class SeasonInfo {
  final int number;
  final String title;
  final List<EpisodeInfo> episodes;

  const SeasonInfo({
    required this.number,
    required this.title,
    required this.episodes,
  });
}

class StreamOption {
  final String quality;
  final int resolution;
  final String url;
  final String format; // 'MP4', 'DASH', 'HLS', 'EMBED'
  final int sizeBytes;
  final String sizeFormatted;
  final String codec;
  final String source;
  final String resourceId;
  final Map<String, String> headers;
  final String? language;

  const StreamOption({
    required this.quality,
    required this.resolution,
    required this.url,
    this.format = 'MP4',
    this.sizeBytes = 0,
    this.sizeFormatted = '',
    this.codec = 'h264',
    this.source = 'Direct',
    this.resourceId = '',
    this.headers = const {},
    this.language,
  });

  bool get isEmbed => format.toUpperCase() == 'EMBED';
  bool get isH264 {
    final c = codec.toLowerCase();
    final u = url.toLowerCase();
    return !(c.contains('265') ||
        c.contains('hevc') ||
        c.contains('hvc1') ||
        c.contains('hev1') ||
        u.contains('h265') ||
        u.contains('hevc'));
  }
}

class SubtitleOption {
  final String id;
  final String language;
  final String code;
  final String url;

  const SubtitleOption({
    required this.id,
    required this.language,
    required this.code,
    required this.url,
  });
}

class MediaDetails {
  final String id;
  final String title;
  final String posterUrl;
  final String description;
  final String year;
  final String rating;
  final String duration;
  final List<String> genres;
  final bool isSeries;
  final String provider;
  final List<SeasonInfo> seasons;
  final List<AudioDub> dubs;
  final List<MediaServerSource> sources;
  final String activeLanguage;
  final String? activeServerId;

  const MediaDetails({
    required this.id,
    required this.title,
    this.posterUrl = '',
    this.description = '',
    this.year = '',
    this.rating = '',
    this.duration = '',
    this.genres = const [],
    this.isSeries = false,
    this.provider = 'moviebox',
    this.seasons = const [],
    this.dubs = const [],
    this.sources = const [],
    this.activeLanguage = 'Original Audio',
    this.activeServerId,
  });
}

class DownloadedMovie {
  final String name;
  final String fileName;
  final String path;
  final int sizeBytes;
  final int modifiedMs;

  const DownloadedMovie({
    required this.name,
    required this.fileName,
    required this.path,
    required this.sizeBytes,
    required this.modifiedMs,
  });

  String get sizeFormatted {
    if (sizeBytes <= 0) return 'Unknown size';
    const units = ['B', 'KB', 'MB', 'GB'];
    double v = sizeBytes.toDouble();
    int i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
  }
}

class PlaybackProgress {
  final String key;
  final String title;
  final int positionMs;
  final int durationMs;
  final int updatedMs;

  const PlaybackProgress({
    required this.key,
    required this.title,
    required this.positionMs,
    required this.durationMs,
    required this.updatedMs,
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'updatedMs': updatedMs,
      };

  factory PlaybackProgress.fromJson(Map<String, dynamic> json) =>
      PlaybackProgress(
        key: json['key'] as String? ?? '',
        title: json['title'] as String? ?? '',
        positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        updatedMs: (json['updatedMs'] as num?)?.toInt() ?? 0,
      );
}

class SubtitleCue {
  final Duration start;
  final Duration end;
  final String text;

  const SubtitleCue({
    required this.start,
    required this.end,
    required this.text,
  });
}

class UpdateInfo {
  final bool hasUpdate;
  final String currentVersion;
  final String latestVersion;
  final String releaseNotes;
  final String releaseUrl;
  final String? apkDownloadUrl;
  final String message;

  const UpdateInfo({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseNotes,
    required this.releaseUrl,
    this.apkDownloadUrl,
    required this.message,
  });
}
