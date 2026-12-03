import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/progress_provider.dart';
import '../services/sound_manager.dart';
import '../widgets/dialogs.dart';
import '../widgets/game_button.dart';
import '../widgets/screen_shell.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider>();
    final sound = context.read<SoundManager>();
    return ScreenShell(
      title: 'SETTINGS',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          _SwitchTile(
            icon: Icons.music_note_rounded,
            color: AppColors.pink,
            title: 'Background Music',
            subtitle: 'Relaxing music on menus and gameplay',
            value: p.musicOn,
            onChanged: (v) {
              p.setMusic(v);
              sound.click();
            },
          ),
          _SwitchTile(
            icon: Icons.volume_up_rounded,
            color: AppColors.sky,
            title: 'Sound Effects',
            subtitle: 'Pouring, clicks and victory sounds',
            value: p.sfxOn,
            onChanged: (v) {
              p.setSfx(v);
              if (v) sound.click();
            },
          ),
          _SwitchTile(
            icon: Icons.vibration_rounded,
            color: AppColors.mint,
            title: 'Vibration',
            subtitle: 'Haptic feedback while you play',
            value: p.vibrationOn,
            onChanged: (v) {
              p.setVibration(v);
              if (v) sound.haptic(HapticKind.medium);
              sound.click();
            },
          ),
          const SizedBox(height: 18),
          GameButton(
            label: 'RESET PROGRESS',
            icon: Icons.delete_forever_rounded,
            colors: AppColors.redGradient,
            height: 52,
            fontSize: 16,
            onTap: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Reset Progress?',
                message:
                    'All levels, stars and best scores will be erased. Settings are kept.',
                confirmLabel: 'Reset',
                icon: Icons.warning_amber_rounded,
              );
              if (ok == true && context.mounted) {
                await context.read<ProgressProvider>().resetProgress();
                if (context.mounted) {
                  showToast(context, 'Progress has been reset', icon: Icons.check_circle_rounded);
                }
              }
            },
          ),
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/images/app_icon.png', width: 56, height: 56),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Color Water Sort',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                      SizedBox(height: 3),
                      Text('Version 1.0.0  •  Works fully offline',
                          style: TextStyle(color: Colors.white60, fontSize: 12.5)),
                      SizedBox(height: 3),
                      Text('Built with Flutter & Dart',
                          style: TextStyle(color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: value ? color.withOpacity(0.7) : Colors.white24, width: 1.3),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value ? color.withOpacity(0.28) : Colors.white.withOpacity(0.08),
            ),
            child: Icon(icon, color: value ? color : Colors.white38),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: Colors.white,
            activeTrackColor: color,
            inactiveThumbColor: Colors.white70,
            inactiveTrackColor: Colors.white24,
          ),
        ],
      ),
    );
  }
}
