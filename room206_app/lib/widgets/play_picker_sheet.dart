import 'package:flutter/material.dart';
import '../services/native_bridge.dart';

enum PlayChoice { mainPlayer, vlc, playit, others }

class PlayPickerSheet {
  static Future<PlayChoice?> show(
    BuildContext context, {
    required String title,
    bool allowMainPlayer = true,
  }) async {
    final vlcInstalled = await NativeBridge.isAppInstalled('org.videolan.vlc');
    final playitInstalled =
        await NativeBridge.isAppInstalled('com.playit.videoplayer');

    if (!context.mounted) return null;

    return showModalBottomSheet<PlayChoice>(
      context: context,
      backgroundColor: const Color(0xFF12151E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Play "$title"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Choose a video player',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 16),
                if (allowMainPlayer)
                  _optionTile(
                    icon: Icons.play_circle_fill_rounded,
                    color: const Color(0xFFF5C518),
                    title: 'Main Player',
                    subtitle: 'Room 206 player • Zoom, Captions, Audio, PiP & Cast',
                    onTap: () => Navigator.pop(ctx, PlayChoice.mainPlayer),
                  ),
                _optionTile(
                  icon: Icons.traffic_rounded,
                  color: const Color(0xFFFF8A00),
                  title: 'VLC Player',
                  subtitle: vlcInstalled
                      ? 'Open directly in VLC for Android'
                      : 'Not detected • will open chooser if missing',
                  onTap: () => Navigator.pop(ctx, PlayChoice.vlc),
                ),
                _optionTile(
                  icon: Icons.ondemand_video_rounded,
                  color: const Color(0xFF00C896),
                  title: 'PLAYit',
                  subtitle: playitInstalled
                      ? 'Open directly in PLAYit'
                      : 'Not detected • will open chooser if missing',
                  onTap: () => Navigator.pop(ctx, PlayChoice.playit),
                ),
                _optionTile(
                  icon: Icons.apps_rounded,
                  color: const Color(0xFF60A5FA),
                  title: 'Others',
                  subtitle: 'Show all video players installed on this phone',
                  onTap: () => Navigator.pop(ctx, PlayChoice.others),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _optionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFF1A1E2B),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white38),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
