import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/storage_service.dart';
import '../services/updater_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storage;
  final UpdaterService updater;

  const SettingsScreen({
    super.key,
    required this.storage,
    required this.updater,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '1.0.0';
  String _preferredLang = 'Telugu';
  bool _autoCheckWednesday = true;
  String? _lastCheckDate;
  bool _checking = false;
  String? _updateStatus;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final ver = await widget.updater.getCurrentVersion();
    final lang = await widget.storage.getPreferredLanguage();
    final autoWed = await widget.storage.isAutoUpdateEnabled();
    final last = await widget.storage.getLastWednesdayCheckDate();
    if (!mounted) return;
    setState(() {
      _version = ver;
      _preferredLang = lang;
      _autoCheckWednesday = autoWed;
      _lastCheckDate = last;
    });
  }

  Future<void> _checkForUpdates() async {
    setState(() {
      _checking = true;
      _updateStatus = 'Checking GitHub for updates...';
    });

    final info = await widget.updater.checkForUpdates();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _updateStatus = info.message;
    });

    if (info.hasUpdate) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF141824),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFF5C518), width: 0.8),
          ),
          title: const Text(
            'Update Available',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            '${info.message}\n\n${info.releaseNotes}',
            style: const TextStyle(color: Colors.white70, fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Later', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF5C518),
                foregroundColor: Colors.black,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                final url = info.apkDownloadUrl ?? info.releaseUrl;
                await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              },
              child: const Text('Download Update'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(info.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0E14),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // App Identity Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF151924),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFF5C518).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Image.asset('assets/icon/room206_icon.png', width: 52, height: 52),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Room 206',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Version $_version • On-Device Engine',
                      style: const TextStyle(color: Color(0xFFF5C518), fontSize: 12.5),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Updates Section
          _sectionLabel('UPDATES'),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF151924),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.system_update_rounded,
                    color: Color(0xFFF5C518),
                  ),
                  title: const Text(
                    'Check for Updates',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _updateStatus ?? 'Check GitHub releases for a newer version',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  trailing: _checking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFF5C518),
                          ),
                        )
                      : const Icon(Icons.chevron_right_rounded, color: Colors.white38),
                  onTap: _checking ? null : _checkForUpdates,
                ),
                const Divider(height: 1, color: Colors.white10),
                SwitchListTile(
                  activeThumbColor: const Color(0xFFF5C518),
                  title: const Text(
                    'Auto-check every Wednesday',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    _lastCheckDate != null
                        ? 'Last checked: $_lastCheckDate'
                        : 'Shows a popup every Wednesday if an update is ready',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  value: _autoCheckWednesday,
                  onChanged: (val) async {
                    setState(() => _autoCheckWednesday = val);
                    await widget.storage.setAutoUpdateEnabled(val);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Playback Preferences
          _sectionLabel('PLAYBACK'),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF151924),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              leading: const Icon(Icons.language_rounded, color: Color(0xFFF5C518)),
              title: const Text(
                'Default Audio Language',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
              ),
              trailing: DropdownButton<String>(
                value: _preferredLang,
                dropdownColor: const Color(0xFF1C2130),
                underline: const SizedBox.shrink(),
                style: const TextStyle(color: Color(0xFFF5C518), fontWeight: FontWeight.w600),
                items: const ['Telugu', 'Hindi', 'Tamil', 'English', 'Japanese']
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (val) async {
                  if (val == null) return;
                  setState(() => _preferredLang = val);
                  await widget.storage.setPreferredLanguage(val);
                },
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Storage
          _sectionLabel('STORAGE'),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF151924),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              leading: const Icon(Icons.history_rounded, color: Colors.white70),
              title: const Text(
                'Clear Search History',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
              ),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await widget.storage.clearSearchHistory();
                if (!mounted) return;
                messenger.showSnackBar(
                  const SnackBar(content: Text('Search history cleared.')),
                );
              },
            ),
          ),

          const SizedBox(height: 28),
          const Center(
            child: Text(
              'Referenced from mesamirh/MovieBox-TUI • King Tech 1120',
              style: TextStyle(color: Colors.white38, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
      );
}
