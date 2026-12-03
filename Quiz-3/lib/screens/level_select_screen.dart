import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/transitions.dart';
import '../logic/level_manager.dart';
import '../providers/progress_provider.dart';
import '../services/sound_manager.dart';
import '../widgets/dialogs.dart';
import '../widgets/screen_shell.dart';
import '../widgets/star_row.dart';
import 'game_screen.dart';

class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<ProgressProvider>();
    return ScreenShell(
      title: 'SELECT LEVEL',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _chip(Icons.star_rounded, '${progress.totalStars}/${progress.maxStars}', AppColors.gold),
                const SizedBox(width: 10),
                _chip(Icons.check_circle_rounded,
                    '${progress.completedCount}/${LevelManager.totalLevels}', AppColors.mint),
                const SizedBox(width: 10),
                _chip(Icons.lock_open_rounded, 'Lv ${progress.unlockedLevel}', AppColors.sky),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.82,
              ),
              itemCount: LevelManager.totalLevels,
              itemBuilder: (context, i) {
                final level = i + 1;
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: Duration(milliseconds: 280 + (i % 24) * 25),
                  curve: Curves.easeOutBack,
                  builder: (_, v, child) => Opacity(
                    opacity: v.clamp(0.0, 1.0).toDouble(),
                    child: Transform.scale(scale: 0.6 + 0.4 * v, child: child),
                  ),
                  child: _LevelTile(level: level, progress: progress),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 5),
            Text(text,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          ],
        ),
      );
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({required this.level, required this.progress});
  final int level;
  final ProgressProvider progress;

  @override
  Widget build(BuildContext context) {
    final unlocked = progress.isUnlocked(level);
    final done = progress.isCompleted(level);
    final isCurrent = unlocked && !done && level == progress.unlockedLevel;

    List<Color> colors;
    if (!unlocked) {
      colors = AppColors.greyGradient;
    } else if (done) {
      colors = AppColors.playGradient;
    } else {
      colors = AppColors.purpleGradient;
    }

    return GestureDetector(
      onTap: () {
        final sound = context.read<SoundManager>();
        if (!unlocked) {
          sound.invalid();
          showToast(context, 'Complete level ${level - 1} to unlock',
              icon: Icons.lock_rounded);
          return;
        }
        sound.click();
        Navigator.of(context).push(fadeSlideRoute(GameScreen(level: level)));
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
          border: Border.all(
            color: isCurrent ? AppColors.gold : Colors.white.withOpacity(0.35),
            width: isCurrent ? 2.6 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: (isCurrent ? AppColors.gold : colors.last).withOpacity(unlocked ? 0.45 : 0.15),
              blurRadius: isCurrent ? 18 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              top: 3,
              left: 10,
              right: 10,
              height: 18,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withOpacity(0.35), Colors.white.withOpacity(0.0)],
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (unlocked)
                    Text('$level',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))]))
                  else
                    const Icon(Icons.lock_rounded, color: Colors.white70, size: 28),
                  const SizedBox(height: 4),
                  if (done)
                    StarRow(stars: progress.starsOf(level), size: 15)
                  else if (unlocked)
                    const StarRow(stars: 0, size: 15)
                  else
                    Text('$level',
                        style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
