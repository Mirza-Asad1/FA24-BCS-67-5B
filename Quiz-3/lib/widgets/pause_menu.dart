import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/progress_provider.dart';
import '../services/sound_manager.dart';
import 'game_button.dart';

/// Pause dialog. Pops with 'resume', 'restart' or 'home'.
class PauseMenu extends StatelessWidget {
  const PauseMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider>();
    final sound = context.read<SoundManager>();
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 30),
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4A1D96), Color(0xFF2A0F5C)],
            ),
            border: Border.all(color: Colors.white24, width: 1.4),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.pause_circle_filled_rounded, color: AppColors.gold, size: 54),
              const SizedBox(height: 6),
              const Text('PAUSED',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3)),
              const SizedBox(height: 18),
              GameButton(
                label: 'RESUME',
                icon: Icons.play_arrow_rounded,
                colors: AppColors.playGradient,
                onTap: () => Navigator.of(context).pop('resume'),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'RESTART',
                icon: Icons.replay_rounded,
                colors: AppColors.blueGradient,
                height: 50,
                fontSize: 16,
                onTap: () => Navigator.of(context).pop('restart'),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'MAIN MENU',
                icon: Icons.home_rounded,
                colors: AppColors.purpleGradient,
                height: 50,
                fontSize: 16,
                onTap: () => Navigator.of(context).pop('home'),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _Toggle(
                    icon: p.musicOn ? Icons.music_note_rounded : Icons.music_off_rounded,
                    label: 'Music',
                    on: p.musicOn,
                    onTap: () {
                      p.setMusic(!p.musicOn);
                      sound.click();
                    },
                  ),
                  _Toggle(
                    icon: p.sfxOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    label: 'Sound',
                    on: p.sfxOn,
                    onTap: () {
                      p.setSfx(!p.sfxOn);
                      sound.click();
                    },
                  ),
                  _Toggle(
                    icon: p.vibrationOn ? Icons.vibration_rounded : Icons.phone_android_rounded,
                    label: 'Vibrate',
                    on: p.vibrationOn,
                    onTap: () {
                      p.setVibration(!p.vibrationOn);
                      sound.click();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: on ? AppColors.mint.withOpacity(0.25) : Colors.white.withOpacity(0.08),
              border: Border.all(color: on ? AppColors.mint : Colors.white24, width: 1.4),
            ),
            child: Icon(icon, color: on ? AppColors.mint : Colors.white54),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}
