import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../logic/level_manager.dart';
import '../providers/progress_provider.dart';
import '../widgets/screen_shell.dart';
import '../widgets/star_row.dart';

class _Ach {
  final String title;
  final String desc;
  final IconData icon;
  final int target;
  final int Function(ProgressProvider) value;
  const _Ach(this.title, this.desc, this.icon, this.target, this.value);
}

final List<_Ach> _achievements = [
  _Ach('First Pour', 'Complete your first level', Icons.water_drop_rounded, 1,
      (p) => p.completedCount),
  _Ach('Warming Up', 'Complete 5 levels', Icons.local_fire_department_rounded, 5,
      (p) => p.completedCount),
  _Ach('Sorting Pro', 'Complete 15 levels', Icons.science_rounded, 15,
      (p) => p.completedCount),
  _Ach('Halfway Hero', 'Complete 30 levels', Icons.flag_rounded, 30,
      (p) => p.completedCount),
  _Ach('Water Master', 'Complete all 60 levels', Icons.workspace_premium_rounded, 60,
      (p) => p.completedCount),
  _Ach('Star Collector', 'Earn 20 stars', Icons.star_rounded, 20, (p) => p.totalStars),
  _Ach('Star Hoarder', 'Earn 75 stars', Icons.stars_rounded, 75, (p) => p.totalStars),
  _Ach('Perfectionist', '3-star 5 levels', Icons.auto_awesome_rounded, 5,
      (p) => p.perfectLevels),
  _Ach('Flawless', '3-star 20 levels', Icons.diamond_rounded, 20, (p) => p.perfectLevels),
  _Ach('Explorer', 'Reach level 10', Icons.explore_rounded, 10, (p) => p.unlockedLevel),
];

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressProvider>();
    final done = p.completed.toList()..sort();
    final unlockedCount =
        _achievements.where((a) => a.value(p) >= a.target).length;

    return ScreenShell(
      title: 'ACHIEVEMENTS',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        children: [
          _summary(p),
          const SizedBox(height: 20),
          _heading('Trophies  $unlockedCount/${_achievements.length}'),
          const SizedBox(height: 10),
          ..._achievements.map((a) => _achTile(a, p)),
          const SizedBox(height: 20),
          _heading('Level Records'),
          const SizedBox(height: 10),
          if (done.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.07),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Complete a level to see your stars and best move count here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            )
          else
            ...done.map((l) => _record(l, p)),
        ],
      ),
    );
  }

  Widget _heading(String t) => Text(t,
      style: const TextStyle(
          color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 0.5));

  Widget _summary(ProgressProvider p) {
    final frac = p.completedCount / LevelManager.totalLevels;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6D3BD8), Color(0xFF3A1480)],
        ),
        border: Border.all(color: Colors.white24, width: 1.3),
        boxShadow: [BoxShadow(color: AppColors.pink.withOpacity(0.25), blurRadius: 24)],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            height: 92,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: frac),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 92,
                    height: 92,
                    child: CircularProgressIndicator(
                      value: v,
                      strokeWidth: 9,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(AppColors.mint),
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Text('${(v * 100).round()}%',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('PLAYER PROGRESS',
                    style: TextStyle(
                        color: Colors.white60,
                        fontSize: 11,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _stat(Icons.check_circle_rounded, AppColors.mint,
                    '${p.completedCount} / ${LevelManager.totalLevels} levels completed'),
                const SizedBox(height: 5),
                _stat(Icons.star_rounded, AppColors.gold,
                    '${p.totalStars} / ${p.maxStars} stars earned'),
                const SizedBox(height: 5),
                _stat(Icons.auto_awesome_rounded, AppColors.pink,
                    '${p.perfectLevels} perfect levels'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(IconData i, Color c, String t) => Row(
        children: [
          Icon(i, color: c, size: 18),
          const SizedBox(width: 7),
          Expanded(
            child: Text(t,
                style: const TextStyle(
                    color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ],
      );

  Widget _achTile(_Ach a, ProgressProvider p) {
    final v = math.min(a.value(p), a.target);
    final unlocked = v >= a.target;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(unlocked ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: unlocked ? AppColors.gold.withOpacity(0.8) : Colors.white24,
          width: unlocked ? 1.6 : 1.1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: unlocked
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFE08A), Color(0xFFE09A1A)],
                    )
                  : null,
              color: unlocked ? null : Colors.white12,
              boxShadow: unlocked
                  ? const [BoxShadow(color: Color(0x66FFC857), blurRadius: 14)]
                  : null,
            ),
            child: Icon(unlocked ? a.icon : Icons.lock_rounded,
                color: unlocked ? Colors.white : Colors.white38, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title,
                    style: TextStyle(
                        color: unlocked ? Colors.white : Colors.white70,
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5)),
                const SizedBox(height: 2),
                Text(a.desc, style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: v / a.target,
                    minHeight: 7,
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation(
                        unlocked ? AppColors.gold : AppColors.sky),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text('$v/${a.target}',
              style: const TextStyle(
                  color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 12.5)),
        ],
      ),
    );
  }

  Widget _record(int level, ProgressProvider p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Text('Level $level',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          const Spacer(),
          StarRow(stars: p.starsOf(level), size: 20),
          const SizedBox(width: 16),
          const Icon(Icons.touch_app_rounded, color: Colors.white54, size: 17),
          const SizedBox(width: 4),
          Text('${p.bestMoves[level] ?? '-'}',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
        ],
      ),
    );
  }
}
