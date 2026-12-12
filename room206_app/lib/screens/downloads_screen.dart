import 'dart:io';
import 'package:flutter/material.dart';
import '../models/media_models.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';
import '../widgets/play_picker_sheet.dart';
import 'player_screen.dart';

class DownloadsScreen extends StatefulWidget {
  final StorageService storage;

  const DownloadsScreen({super.key, required this.storage});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  List<DownloadedMovie> _files = [];
  Map<String, PlaybackProgress> _progressMap = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final files = await NativeBridge.listDownloadedFiles();
    final prog = <String, PlaybackProgress>{};
    for (final f in files) {
      final p = await widget.storage.getProgress('local:${f.path}');
      if (p != null) prog[f.path] = p;
    }
    if (!mounted) return;
    setState(() {
      _files = files;
      _progressMap = prog;
      _loading = false;
    });
  }

  Future<void> _playFile(DownloadedMovie file) async {
    final choice = await PlayPickerSheet.show(
      context,
      title: file.name,
      allowMainPlayer: true,
    );
    if (choice == null || !mounted) return;

    final resumeMs = _progressMap[file.path]?.positionMs ?? 0;

    if (choice == PlayChoice.mainPlayer) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: file.name,
            progressKey: 'local:${file.path}',
            streams: [
              StreamOption(
                quality: 'Offline',
                resolution: 1080,
                url: file.path,
                format: 'MP4',
                source: 'Local Storage',
              ),
            ],
            isLocalFile: true,
            initialPositionMs: resumeMs,
            storage: widget.storage,
          ),
        ),
      );
      await _refresh();
    } else {
      final target = choice == PlayChoice.vlc
          ? 'vlc'
          : choice == PlayChoice.playit
              ? 'playit'
              : 'chooser';
      await NativeBridge.launchExternalPlayer(
        url: file.path,
        title: file.name,
        target: target,
        positionMs: resumeMs,
        isLocal: true,
      );
    }
  }

  Future<void> _deleteFile(DownloadedMovie file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141824),
        title: const Text('Delete download?', style: TextStyle(color: Colors.white)),
        content: Text(
          file.fileName,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final f = File(file.path);
      if (await f.exists()) await f.delete();
      await _refresh();
    } catch (_) {}
  }

  String _formatDuration(int ms) {
    final s = ms ~/ 1000;
    final m = s ~/ 60;
    final rem = s % 60;
    return '${m}m ${rem.toString().padLeft(2, '0')}s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0E14),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Downloads', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFF5C518)))
          : _files.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_open_rounded,
                          color: Colors.white24,
                          size: 64,
                        ),
                        SizedBox(height: 14),
                        Text(
                          'No downloads yet',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Movies saved to Downloads/Room 206 will appear here for offline playback.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: _files.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final f = _files[idx];
                    final p = _progressMap[f.path];
                    return Material(
                      color: const Color(0xFF151924),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: () => _playFile(f),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5C518).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Color(0xFFF5C518),
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      f.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      [
                                        f.sizeFormatted,
                                        if (p != null)
                                          'Resume at ${_formatDuration(p.positionMs)}',
                                      ].join(' • '),
                                      style: const TextStyle(
                                        color: Color(0xFFF5C518),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.white38,
                                ),
                                onPressed: () => _deleteFile(f),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
