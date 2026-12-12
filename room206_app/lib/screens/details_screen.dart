import 'package:flutter/material.dart';
import '../models/media_models.dart';
import '../services/download_service.dart';
import '../services/native_bridge.dart';
import '../services/providers_service.dart';
import '../services/storage_service.dart';
import '../widgets/play_picker_sheet.dart';
import 'player_screen.dart';

class DetailsScreen extends StatefulWidget {
  final MediaItem item;
  final ProvidersService providers;
  final StorageService storage;

  const DetailsScreen({
    super.key,
    required this.item,
    required this.providers,
    required this.storage,
  });

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  MediaDetails? _details;
  List<StreamOption> _streams = [];
  List<SubtitleOption> _subtitles = [];
  bool _loadingDetails = true;
  bool _loadingStreams = false;
  String? _error;

  int _selectedSourceIdx = 0;
  int _selectedSeasonIdx = 0;
  int _selectedEpisodeIdx = 0;
  int _selectedStreamIdx = 0;
  String _activeLang = 'Telugu';
  bool _isDownloading = false;
  double _downloadProgress = 0;
  String _downloadStatus = '';

  List<MediaServerSource> get _allSources => widget.item.sources.isNotEmpty
      ? widget.item.sources
      : [
          MediaServerSource(
            id: widget.item.id,
            provider: widget.item.provider,
            label: 'Server 1',
          ),
        ];

  MediaServerSource get _currentSource =>
      _allSources[_selectedSourceIdx.clamp(0, _allSources.length - 1)];

  SeasonInfo? get _currentSeason {
    final s = _details?.seasons ?? const [];
    if (s.isEmpty) return null;
    return s[_selectedSeasonIdx.clamp(0, s.length - 1)];
  }

  EpisodeInfo? get _currentEpisode {
    final eps = _currentSeason?.episodes ?? const [];
    if (eps.isEmpty) return null;
    return eps[_selectedEpisodeIdx.clamp(0, eps.length - 1)];
  }

  String _progressKey() {
    final ep = _currentEpisode;
    return '${widget.item.title.toLowerCase()}|${ep?.season ?? 0}|${ep?.episode ?? 0}';
  }

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  Future<void> _initLoad() async {
    _activeLang = await widget.storage.getPreferredLanguage();
    await _loadDetailsForCurrentSource();
  }

  Future<void> _loadDetailsForCurrentSource() async {
    setState(() {
      _loadingDetails = true;
      _error = null;
      _streams = [];
      _subtitles = [];
    });

    try {
      final d = await widget.providers.getDetailsForSource(
        _currentSource,
        allSources: _allSources,
        preferredLang: _activeLang,
      );
      if (!mounted) return;
      setState(() {
        _details = d;
        _activeLang = d.activeLanguage;
        _selectedSeasonIdx = 0;
        _selectedEpisodeIdx = 0;
        _loadingDetails = false;
      });
      await _loadStreams();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDetails = false;
        _error = 'Failed to load details from ${_currentSource.label}. Try another server.';
      });
    }
  }

  Future<void> _loadStreams({String? overrideSubjectId}) async {
    final ep = _currentEpisode;
    setState(() {
      _loadingStreams = true;
      _selectedStreamIdx = 0;
    });

    try {
      final src = overrideSubjectId != null
          ? _currentSource.copyWith(id: overrideSubjectId)
          : _currentSource;
      final sList = await widget.providers.getStreamsForSource(
        src,
        season: ep?.season ?? 0,
        episode: ep?.episode ?? 0,
        episodeInfo: ep,
        language: _activeLang,
      );
      if (!mounted) return;
      setState(() {
        _streams = sList;
        _loadingStreams = false;
      });

      // Fetch subtitles in background (sibling resource_id fallback included)
      final rid = sList.isNotEmpty ? sList.first.resourceId : '';
      final subs = await widget.providers.getCaptionsForSource(
        src,
        resourceId: rid,
        season: ep?.season ?? 0,
        episode: ep?.episode ?? 0,
      );
      if (mounted) setState(() => _subtitles = subs);
    } catch (_) {
      if (mounted) setState(() => _loadingStreams = false);
    }
  }

  Future<void> _onDubTapped(AudioDub dub) async {
    setState(() => _activeLang = dub.language);
    if (dub.provider == 'moviebox' && dub.serverId != null) {
      await _loadStreams(overrideSubjectId: dub.serverId);
      return;
    }
    // Cross-server auto-switch if another server supports this language
    final matchIdx = _allSources.indexWhere((s) =>
        s.languages.any((l) => l.toLowerCase() == dub.language.toLowerCase()));
    if (matchIdx != -1 && matchIdx != _selectedSourceIdx) {
      setState(() => _selectedSourceIdx = matchIdx);
      await _loadDetailsForCurrentSource();
      return;
    }
    await _loadStreams();
  }

  Future<void> _onPlayPressed() async {
    if (_streams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No streams available yet. Try another server.')),
      );
      return;
    }

    final stream = _streams[_selectedStreamIdx.clamp(0, _streams.length - 1)];
    final ep = _currentEpisode;
    final displayTitle = ep != null
        ? '${_details?.title ?? widget.item.title} • S${ep.season}E${ep.episode}'
        : (_details?.title ?? widget.item.title);

    final choice = await PlayPickerSheet.show(
      context,
      title: displayTitle,
      allowMainPlayer: true,
    );
    if (choice == null || !mounted) return;

    final progress = await widget.storage.getProgress(_progressKey());
    final resumeMs = progress?.positionMs ?? 0;
    final subUrl = _subtitles.isNotEmpty ? _subtitles.first.url : null;

    if (choice == PlayChoice.mainPlayer) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: displayTitle,
            progressKey: _progressKey(),
            streams: _streams,
            initialStreamIndex: _selectedStreamIdx,
            subtitles: _subtitles,
            dubs: _details?.dubs ?? const [],
            activeLanguage: _activeLang,
            initialPositionMs: resumeMs,
            storage: widget.storage,
            onSwitchLanguage: (dub) async {
              await _onDubTapped(dub);
              return _streams;
            },
          ),
        ),
      );
    } else {
      final target = choice == PlayChoice.vlc
          ? 'vlc'
          : choice == PlayChoice.playit
              ? 'playit'
              : 'chooser';
      final ok = await NativeBridge.launchExternalPlayer(
        url: stream.url,
        title: displayTitle,
        subtitleUrl: subUrl,
        target: target,
        headers: stream.headers,
        positionMs: resumeMs,
      );
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open external player on this device.')),
        );
      }
    }
  }

  Future<void> _onDownloadPressed() async {
    final downloadable = _streams.where((s) => !s.isEmbed && s.format != 'DASH').toList();
    if (downloadable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Direct MP4 download not available for this server. Try another server.'),
        ),
      );
      return;
    }

    var chosenStream = downloadable.first;
    SubtitleOption? chosenSub;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF12151E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Download to Downloads/Room 206',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Quality', style: TextStyle(color: Colors.white54, fontSize: 12)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: downloadable.map((s) {
                    final sel = s.url == chosenStream.url;
                    return ChoiceChip(
                      selected: sel,
                      selectedColor: const Color(0xFFF5C518),
                      backgroundColor: const Color(0xFF1C2130),
                      label: Text(
                        s.sizeFormatted.isNotEmpty
                            ? '${s.quality} (${s.sizeFormatted})'
                            : s.quality,
                        style: TextStyle(
                          color: sel ? Colors.black : Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      onSelected: (_) => setModalState(() => chosenStream = s),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text('Subtitle', style: TextStyle(color: Colors.white54, fontSize: 12)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      selected: chosenSub == null,
                      selectedColor: const Color(0xFFF5C518),
                      backgroundColor: const Color(0xFF1C2130),
                      label: Text(
                        'No Subtitle',
                        style: TextStyle(
                          color: chosenSub == null ? Colors.black : Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      onSelected: (_) => setModalState(() => chosenSub = null),
                    ),
                    ..._subtitles.take(5).map((sub) {
                      final sel = chosenSub?.url == sub.url;
                      return ChoiceChip(
                        selected: sel,
                        selectedColor: const Color(0xFFF5C518),
                        backgroundColor: const Color(0xFF1C2130),
                        label: Text(
                          sub.language,
                          style: TextStyle(
                            color: sel ? Colors.black : Colors.white,
                            fontSize: 12,
                          ),
                        ),
                        onSelected: (_) => setModalState(() => chosenSub = sub),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF5C518),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text(
                      'Start Download',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final ep = _currentEpisode;
    final title = ep != null
        ? '${_details?.title ?? widget.item.title} S${ep.season}E${ep.episode}'
        : (_details?.title ?? widget.item.title);

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
      _downloadStatus = 'Starting download...';
    });

    try {
      final path = await DownloadService.downloadVideo(
        url: chosenStream.url,
        title: title,
        languageLabel: _activeLang,
        qualityLabel: chosenStream.quality,
        subtitleUrl: chosenSub?.url,
        headers: chosenStream.headers,
        onProgress: (p, status) {
          if (mounted) {
            setState(() {
              _downloadProgress = p;
              _downloadStatus = status;
            });
          }
        },
      );
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved: $path')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _details?.title ?? widget.item.title;
    final poster = _details?.posterUrl.isNotEmpty == true
        ? _details!.posterUrl
        : widget.item.posterUrl;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0E14),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: _loadingDetails
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFF5C518)))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        if (_allSources.length > 1) _buildServerChips(),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                  children: [
                    // Poster + Header
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 112,
                            height: 166,
                            child: poster.isNotEmpty
                                ? Image.network(
                                    poster,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: const Color(0xFF1A1E2B),
                                      child: const Icon(Icons.movie_rounded,
                                          color: Colors.white24, size: 40),
                                    ),
                                  )
                                : Container(
                                    color: const Color(0xFF1A1E2B),
                                    child: const Icon(Icons.movie_rounded,
                                        color: Colors.white24, size: 40),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (_details?.year.isNotEmpty == true)
                                    _badge(_details!.year),
                                  if (_details?.rating.isNotEmpty == true)
                                    _badge('★ ${_details!.rating}', gold: true),
                                  _badge(_details?.isSeries == true ? 'SERIES' : 'MOVIE'),
                                ],
                              ),
                              if (_details?.description.isNotEmpty == true) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _details!.description,
                                  maxLines: 5,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Action Buttons: Play & Download
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF5C518),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _onPlayPressed,
                            icon: const Icon(Icons.play_arrow_rounded, size: 26),
                            label: const Text(
                              'Play',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _isDownloading ? null : _onDownloadPressed,
                            icon: const Icon(Icons.download_rounded, size: 21),
                            label: const Text(
                              'Download',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_isDownloading) ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: _downloadProgress > 0 ? _downloadProgress : null,
                        color: const Color(0xFFF5C518),
                        backgroundColor: Colors.white12,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _downloadStatus,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],

                    const SizedBox(height: 22),

                    // Select Server
                    _sectionTitle('Select Server'),
                    const SizedBox(height: 8),
                    _buildServerChips(),

                    // Audio Languages (Telugu prioritized)
                    if (_details?.dubs.isNotEmpty == true) ...[
                      const SizedBox(height: 20),
                      _sectionTitle('Available Audio Languages'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _details!.dubs.map((dub) {
                          final sel = dub.language.toLowerCase() ==
                              _activeLang.toLowerCase();
                          return ChoiceChip(
                            selected: sel,
                            selectedColor: const Color(0xFFF5C518),
                            backgroundColor: const Color(0xFF171B26),
                            side: BorderSide(
                              color: sel ? const Color(0xFFF5C518) : Colors.white12,
                            ),
                            label: Text(
                              dub.language,
                              style: TextStyle(
                                color: sel ? Colors.black : Colors.white,
                                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 12.5,
                              ),
                            ),
                            onSelected: (_) => _onDubTapped(dub),
                          );
                        }).toList(),
                      ),
                    ],

                    // Qualities
                    const SizedBox(height: 20),
                    _sectionTitle('Stream Quality'),
                    const SizedBox(height: 8),
                    if (_loadingStreams)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFF5C518),
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Fetching streams...',
                              style: TextStyle(color: Colors.white54, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    else if (_streams.isEmpty)
                      const Text(
                        'No playable streams found for this server.',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(_streams.length, (idx) {
                          final s = _streams[idx];
                          final sel = idx == _selectedStreamIdx;
                          return ChoiceChip(
                            selected: sel,
                            selectedColor: const Color(0xFFF5C518),
                            backgroundColor: const Color(0xFF171B26),
                            label: Text(
                              s.sizeFormatted.isNotEmpty
                                  ? '${s.quality} • ${s.sizeFormatted}'
                                  : '${s.quality} • ${s.format}',
                              style: TextStyle(
                                color: sel ? Colors.black : Colors.white,
                                fontSize: 12,
                                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                            onSelected: (_) => setState(() => _selectedStreamIdx = idx),
                          );
                        }),
                      ),

                    // Seasons & Episodes
                    if (_details?.seasons.isNotEmpty == true) ...[
                      const SizedBox(height: 22),
                      _sectionTitle('Seasons & Episodes'),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _details!.seasons.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final se = _details!.seasons[idx];
                            final sel = idx == _selectedSeasonIdx;
                            return ChoiceChip(
                              selected: sel,
                              selectedColor: const Color(0xFFF5C518),
                              backgroundColor: const Color(0xFF171B26),
                              label: Text(
                                se.title,
                                style: TextStyle(
                                  color: sel ? Colors.black : Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onSelected: (_) {
                                setState(() {
                                  _selectedSeasonIdx = idx;
                                  _selectedEpisodeIdx = 0;
                                });
                                _loadStreams();
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(
                          _currentSeason?.episodes.length ?? 0,
                          (idx) {
                            final ep = _currentSeason!.episodes[idx];
                            final sel = idx == _selectedEpisodeIdx;
                            return ChoiceChip(
                              selected: sel,
                              selectedColor: const Color(0xFFF5C518),
                              backgroundColor: const Color(0xFF171B26),
                              label: Text(
                                'EP ${ep.episode}',
                                style: TextStyle(
                                  color: sel ? Colors.black : Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                              onSelected: (_) {
                                setState(() => _selectedEpisodeIdx = idx);
                                _loadStreams();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
    );
  }

  Widget _buildServerChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(_allSources.length, (idx) {
        final src = _allSources[idx];
        final sel = idx == _selectedSourceIdx;
        return ChoiceChip(
          selected: sel,
          selectedColor: const Color(0xFFF5C518),
          backgroundColor: const Color(0xFF171B26),
          label: Text(
            src.label,
            style: TextStyle(
              color: sel ? Colors.black : Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
          onSelected: (_) {
            if (idx == _selectedSourceIdx) return;
            setState(() => _selectedSourceIdx = idx);
            _loadDetailsForCurrentSource();
          },
        );
      }),
    );
  }

  Widget _sectionTitle(String text) => Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
        ),
      );

  Widget _badge(String text, {bool gold = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: gold
              ? const Color(0xFFF5C518).withValues(alpha: 0.16)
              : const Color(0xFF1B2030),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: gold
                ? const Color(0xFFF5C518).withValues(alpha: 0.5)
                : Colors.white12,
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: gold ? const Color(0xFFF5C518) : Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
