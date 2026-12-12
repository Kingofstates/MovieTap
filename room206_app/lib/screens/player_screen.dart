import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/media_models.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';
import '../services/subtitle_parser.dart';

class PlayerScreen extends StatefulWidget {
  final String title;
  final String progressKey;
  final List<StreamOption> streams;
  final int initialStreamIndex;
  final List<SubtitleOption> subtitles;
  final List<AudioDub> dubs;
  final String activeLanguage;
  final int initialPositionMs;
  final bool isLocalFile;
  final StorageService storage;
  final Future<List<StreamOption>> Function(AudioDub dub)? onSwitchLanguage;

  const PlayerScreen({
    super.key,
    required this.title,
    required this.progressKey,
    required this.streams,
    this.initialStreamIndex = 0,
    this.subtitles = const [],
    this.dubs = const [],
    this.activeLanguage = 'Telugu',
    this.initialPositionMs = 0,
    this.isLocalFile = false,
    required this.storage,
    this.onSwitchLanguage,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _controller;
  WebViewController? _webController;
  final TransformationController _zoomController = TransformationController();

  late List<StreamOption> _streams;
  late int _streamIdx;
  late String _activeLang;

  bool _initializing = true;
  bool _showControls = true;
  bool _isInPip = false;
  bool _isDragging = false;
  double _dragValueMs = 0;
  BoxFit _videoFit = BoxFit.contain;
  String? _error;

  String? _seekIndicator;
  Timer? _hideControlsTimer;
  Timer? _seekIndicatorTimer;
  Timer? _saveProgressTimer;

  // Subtitles
  SubtitleOption? _activeSub;
  List<SubtitleCue> _cues = [];
  String? _currentCueText;

  StreamOption get _currentStream =>
      _streams[_streamIdx.clamp(0, _streams.length - 1)];

  @override
  void initState() {
    super.initState();
    _streams = List<StreamOption>.from(widget.streams);
    _streamIdx = widget.initialStreamIndex.clamp(0, _streams.length - 1);
    _activeLang = widget.activeLanguage;

    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);

    NativeBridge.onPipChanged = (active) {
      if (mounted) setState(() => _isInPip = active);
    };

    _initCurrentStream(seekToMs: widget.initialPositionMs);

    _saveProgressTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _saveCurrentProgress(),
    );
  }

  @override
  void dispose() {
    _saveCurrentProgress();
    _hideControlsTimer?.cancel();
    _seekIndicatorTimer?.cancel();
    _saveProgressTimer?.cancel();
    NativeBridge.setVideoPlaying(false);
    NativeBridge.onPipChanged = null;
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    _zoomController.dispose();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Future<void> _initCurrentStream({int seekToMs = 0}) async {
    setState(() {
      _initializing = true;
      _error = null;
    });

    await _controller?.dispose();
    _controller = null;
    _webController = null;

    if (_streams.isEmpty) {
      setState(() {
        _initializing = false;
        _error = 'No playable stream available.';
      });
      return;
    }

    final stream = _currentStream;

    if (stream.isEmbed) {
      final wc = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..loadRequest(
          Uri.parse(stream.url),
          headers: stream.headers,
        );
      setState(() {
        _webController = wc;
        _initializing = false;
      });
      await NativeBridge.setVideoPlaying(true);
      return;
    }

    try {
      final VideoPlayerController ctrl = widget.isLocalFile
          ? VideoPlayerController.file(File(stream.url))
          : VideoPlayerController.networkUrl(
              Uri.parse(stream.url),
              httpHeaders: stream.headers,
            );

      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }

      if (seekToMs > 2000 && seekToMs < ctrl.value.duration.inMilliseconds) {
        await ctrl.seekTo(Duration(milliseconds: seekToMs));
      }

      ctrl.addListener(_onVideoTick);
      await ctrl.play();

      setState(() {
        _controller = ctrl;
        _initializing = false;
      });

      await NativeBridge.setVideoPlaying(true);
      _scheduleHideControls();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Playback failed (${e.toString().split('\n').first}). Try another quality or external player.';
      });
      await NativeBridge.setVideoPlaying(false);
    }
  }

  void _onVideoTick() {
    final c = _controller;
    if (c == null || !mounted) return;
    NativeBridge.setVideoPlaying(c.value.isPlaying);

    if (_cues.isNotEmpty) {
      final next = SubtitleParser.cueAt(_cues, c.value.position);
      if (next != _currentCueText) {
        setState(() => _currentCueText = next);
        return;
      }
    }
    if (_showControls && !_isDragging) {
      setState(() {});
    }
  }

  Future<void> _saveCurrentProgress() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    await widget.storage.saveProgress(
      key: widget.progressKey,
      title: widget.title,
      positionMs: c.value.position.inMilliseconds,
      durationMs: c.value.duration.inMilliseconds,
    );
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _showControls && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHideControls();
  }

  Future<void> _seekBy(int seconds) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final dur = c.value.duration;
    final target = c.value.position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > dur ? dur : target);
    await c.seekTo(clamped);

    _seekIndicatorTimer?.cancel();
    setState(() {
      _seekIndicator = seconds > 0 ? '+${seconds}s' : '${seconds}s';
    });
    _seekIndicatorTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _seekIndicator = null);
    });
  }

  Future<void> _selectSubtitle(SubtitleOption? sub) async {
    setState(() {
      _activeSub = sub;
      _cues = [];
      _currentCueText = null;
    });
    if (sub == null) return;
    try {
      final parsed = await SubtitleParser.fetchAndParse(sub.url);
      if (mounted) setState(() => _cues = parsed);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load subtitle track.')),
        );
      }
    }
  }

  void _cycleZoomPreset() {
    setState(() {
      _zoomController.value = Matrix4.identity();
      if (_videoFit == BoxFit.contain) {
        _videoFit = BoxFit.cover;
      } else if (_videoFit == BoxFit.cover) {
        _videoFit = BoxFit.fill;
      } else {
        _videoFit = BoxFit.contain;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 900),
        content: Text(
          _videoFit == BoxFit.contain
              ? 'Zoom: Fit'
              : _videoFit == BoxFit.cover
                  ? 'Zoom: Crop Fill'
                  : 'Zoom: Stretch',
        ),
      ),
    );
  }

  void _openQualityMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141824),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Video Quality',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ...List.generate(_streams.length, (i) {
              final s = _streams[i];
              final sel = i == _streamIdx;
              return ListTile(
                leading: Icon(
                  sel ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: sel ? const Color(0xFFF5C518) : Colors.white38,
                ),
                title: Text(s.quality, style: const TextStyle(color: Colors.white)),
                subtitle: Text(
                  '${s.format}${s.sizeFormatted.isNotEmpty ? ' • ${s.sizeFormatted}' : ''}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  final pos = _controller?.value.position.inMilliseconds ?? 0;
                  setState(() => _streamIdx = i);
                  _initCurrentStream(seekToMs: pos);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openAudioMenu() {
    if (widget.dubs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only one audio track available for this stream.')),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141824),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Audio Language',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ...widget.dubs.map((dub) {
              final sel = dub.language.toLowerCase() == _activeLang.toLowerCase();
              return ListTile(
                leading: Icon(
                  sel ? Icons.check_circle_rounded : Icons.audiotrack_rounded,
                  color: sel ? const Color(0xFFF5C518) : Colors.white54,
                ),
                title: Text(dub.language, style: const TextStyle(color: Colors.white)),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (widget.onSwitchLanguage == null) return;
                  final pos = _controller?.value.position.inMilliseconds ?? 0;
                  setState(() {
                    _activeLang = dub.language;
                    _initializing = true;
                  });
                  final updated = await widget.onSwitchLanguage!(dub);
                  if (!mounted || updated.isEmpty) {
                    if (mounted) setState(() => _initializing = false);
                    return;
                  }
                  setState(() {
                    _streams = updated;
                    _streamIdx = 0;
                  });
                  await _initCurrentStream(seekToMs: pos);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openSubtitlesMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141824),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Captions / Subtitles',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: Icon(
                _activeSub == null ? Icons.check_circle_rounded : Icons.subtitles_off_rounded,
                color: _activeSub == null ? const Color(0xFFF5C518) : Colors.white54,
              ),
              title: const Text('Off', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _selectSubtitle(null);
              },
            ),
            ...widget.subtitles.map((sub) {
              final sel = _activeSub?.url == sub.url;
              return ListTile(
                leading: Icon(
                  sel ? Icons.check_circle_rounded : Icons.closed_caption_rounded,
                  color: sel ? const Color(0xFFF5C518) : Colors.white54,
                ),
                title: Text(sub.language, style: const TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _selectSubtitle(sub);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // WebView fallback for embed servers like WatchAnimeWorld /dub-player/
    if (_webController != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: _isInPip
            ? null
            : AppBar(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                actions: [
                  IconButton(
                    tooltip: 'Cast',
                    icon: const Icon(Icons.cast_rounded),
                    onPressed: () => NativeBridge.castMedia(
                      url: _currentStream.url,
                      title: widget.title,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Mini Player',
                    icon: const Icon(Icons.picture_in_picture_alt_rounded),
                    onPressed: () => NativeBridge.enterPip(),
                  ),
                ],
              ),
        body: WebViewWidget(controller: _webController!),
      );
    }

    final c = _controller;
    final duration = c?.value.duration ?? Duration.zero;
    final position = _isDragging
        ? Duration(milliseconds: _dragValueMs.toInt())
        : (c?.value.position ?? Duration.zero);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Video surface with 2-finger pinch-to-zoom!
          if (c != null && c.value.isInitialized)
            InteractiveViewer(
              transformationController: _zoomController,
              minScale: 1.0,
              maxScale: 3.0,
              child: FittedBox(
                fit: _videoFit,
                child: SizedBox(
                  width: c.value.size.width > 0 ? c.value.size.width : 1280,
                  height: c.value.size.height > 0 ? c.value.size.height : 720,
                  child: VideoPlayer(c),
                ),
              ),
            ),

          if (_initializing)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFFF5C518)),
            ),

          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            ),

          // Gesture Layer: Single-tap shows controls, Double-tap left/right seeks 10s
          if (!_isInPip)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleControls,
                    onDoubleTap: () => _seekBy(-10),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleControls,
                    onDoubleTap: () => _seekBy(10),
                  ),
                ),
              ],
            ),

          // Double-tap seek indicator
          if (_seekIndicator != null && !_isInPip)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFF5C518)),
                ),
                child: Text(
                  _seekIndicator!,
                  style: const TextStyle(
                    color: Color(0xFFF5C518),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

          // Clean single subtitle overlay
          if (_currentCueText != null && _currentCueText!.isNotEmpty)
            Positioned(
              left: 24,
              right: 24,
              bottom: _showControls && !_isInPip ? 88 : 24,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _currentCueText!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Controls overlay (hidden automatically in PiP mode)
          if (_showControls && !_isInPip && c != null && c.value.isInitialized)
            IgnorePointer(
              ignoring: false,
              child: Container(
                color: Colors.black.withValues(alpha: 0.35),
                child: SafeArea(
                  child: Column(
                    children: [
                      // Top Bar: Back, Title, Cast, PiP, Zoom
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Screen Cast',
                              icon: const Icon(Icons.cast_rounded, color: Colors.white),
                              onPressed: () => NativeBridge.castMedia(
                                url: _currentStream.url,
                                title: widget.title,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Mini Player',
                              icon: const Icon(Icons.picture_in_picture_alt_rounded,
                                  color: Colors.white),
                              onPressed: () => NativeBridge.enterPip(),
                            ),
                            IconButton(
                              tooltip: 'Zoom / Fit',
                              icon: const Icon(Icons.aspect_ratio_rounded, color: Colors.white),
                              onPressed: _cycleZoomPreset,
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // Center Transport Controls: -10s, Play/Pause, +10s
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            iconSize: 40,
                            color: Colors.white,
                            icon: const Icon(Icons.replay_10_rounded),
                            onPressed: () => _seekBy(-10),
                          ),
                          const SizedBox(width: 28),
                          IconButton(
                            iconSize: 60,
                            color: const Color(0xFFF5C518),
                            icon: Icon(
                              c.value.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                            ),
                            onPressed: () {
                              setState(() {
                                c.value.isPlaying ? c.pause() : c.play();
                              });
                              _scheduleHideControls();
                            },
                          ),
                          const SizedBox(width: 28),
                          IconButton(
                            iconSize: 40,
                            color: Colors.white,
                            icon: const Icon(Icons.forward_10_rounded),
                            onPressed: () => _seekBy(10),
                          ),
                        ],
                      ),

                      const Spacer(),

                      // Bottom Timeline Bar + Audio / Captions / Quality
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Text(
                                  _fmt(position),
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 7,
                                      ),
                                      overlayShape: const RoundSliderOverlayShape(
                                        overlayRadius: 14,
                                      ),
                                    ),
                                    child: Slider(
                                      activeColor: const Color(0xFFF5C518),
                                      inactiveColor: Colors.white24,
                                      min: 0,
                                      max: duration.inMilliseconds > 0
                                          ? duration.inMilliseconds.toDouble()
                                          : 1.0,
                                      value: position.inMilliseconds
                                          .clamp(
                                            0,
                                            duration.inMilliseconds > 0
                                                ? duration.inMilliseconds
                                                : 1,
                                          )
                                          .toDouble(),
                                      onChangeStart: (v) {
                                        _hideControlsTimer?.cancel();
                                        setState(() {
                                          _isDragging = true;
                                          _dragValueMs = v;
                                        });
                                      },
                                      onChanged: (v) => setState(() => _dragValueMs = v),
                                      onChangeEnd: (v) async {
                                        await c.seekTo(Duration(milliseconds: v.toInt()));
                                        if (mounted) {
                                          setState(() => _isDragging = false);
                                          _scheduleHideControls();
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                Text(
                                  _fmt(duration),
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                TextButton.icon(
                                  onPressed: _openAudioMenu,
                                  icon: const Icon(Icons.audiotrack_rounded,
                                      color: Colors.white, size: 18),
                                  label: Text(
                                    _activeLang,
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openSubtitlesMenu,
                                  icon: Icon(
                                    _activeSub != null
                                        ? Icons.closed_caption_rounded
                                        : Icons.closed_caption_off_rounded,
                                    color: _activeSub != null
                                        ? const Color(0xFFF5C518)
                                        : Colors.white,
                                    size: 18,
                                  ),
                                  label: Text(
                                    _activeSub?.language ?? 'Captions',
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openQualityMenu,
                                  icon: const Icon(Icons.tune_rounded,
                                      color: Colors.white, size: 18),
                                  label: Text(
                                    _currentStream.quality,
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
