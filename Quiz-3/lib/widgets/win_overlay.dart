import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../logic/level_manager.dart';
import 'confetti.dart';
import 'game_button.dart';

/// Level-completed screen with confetti, animated stars and stats.
class WinOverlay extends StatefulWidget {
  const WinOverlay({
    super.key,
    required this.level,
    required this.moves,
    required this.stars,
    required this.par,
    required this.best,
    required this.newBest,
    required this.hasNext,
    required this.onNext,
    required this.onReplay,
    required this.onHome,
    required this.onLevels,
  });

  final int level;
  final int moves;
  final int stars;
  final int par;
  final int? best;
  final bool newBest;
  final bool hasNext;
  final VoidCallback onNext;
  final VoidCallback onReplay;
  final VoidCallback onHome;
  final VoidCallback onLevels;

  @override
  State<WinOverlay> createState() => _WinOverlayState();
}

class _WinOverlayState extends State<WinOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String get _title {
    switch (widget.stars) {
      case 3:
        return 'Perfect!';
      case 2:
        return 'Excellent!';
      default:
        return 'Level Completed!';
    }
  }

  Animation<double> _iv(double a, double b, Curve curve) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  @override
  Widget build(BuildContext context) {
    final card = _iv(0.0, 0.35, Curves.easeOutBack);
    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: _iv(0, 0.2, Curves.easeOut),
          child: const ColoredBox(color: Color(0xCC0B0420)),
        ),
        const ConfettiLayer(),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ScaleTransition(
                scale: card,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 380),
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF4A1D96), Color(0xFF2A0F5C)],
                    ),
                    border: Border.all(color: Colors.white24, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.pink.withOpacity(0.35),
                        blurRadius: 40,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 74,
                        height: 74,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFE08A), Color(0xFFE09A1A)],
                          ),
                          boxShadow: [
                            BoxShadow(color: Color(0x88FFC857), blurRadius: 24),
                          ],
                        ),
                        child: const Icon(Icons.emoji_events_rounded,
                            color: Colors.white, size: 42),
                      ),
                      const SizedBox(height: 14),
                      ShaderMask(
                        shaderCallback: (r) => const LinearGradient(
                          colors: [Color(0xFFFFE08A), Color(0xFFFF8FC7)],
                        ).createShader(r),
                        child: Text(
                          _title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Level ${widget.level}',
                          style: const TextStyle(color: Colors.white70, fontSize: 15)),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (i) {
                          final on = i < widget.stars;
                          final anim = _iv(0.30 + i * 0.16, 0.55 + i * 0.16, Curves.elasticOut);
                          return ScaleTransition(
                            scale: anim,
                            child: Padding(
                              padding: EdgeInsets.only(top: i == 1 ? 0 : 10, left: 2, right: 2),
                              child: Icon(
                                on ? Icons.star_rounded : Icons.star_outline_rounded,
                                size: i == 1 ? 64 : 52,
                                color: on ? AppColors.gold : Colors.white30,
                                shadows: on
                                    ? const [Shadow(color: Color(0xAAFFC857), blurRadius: 18)]
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _stat('MOVES', '${widget.moves}'),
                            _stat('BEST', widget.best == null ? '-' : '${widget.best}'),
                            _stat('3★ GOAL', '≤${LevelManager.threeStarLimit(widget.par)}'),
                          ],
                        ),
                      ),
                      if (widget.newBest) ...[
                        const SizedBox(height: 10),
                        const Text('New best score!',
                            style: TextStyle(
                                color: AppColors.mint,
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                      ],
                      const SizedBox(height: 18),
                      if (widget.hasNext)
                        GameButton(
                          label: 'NEXT LEVEL',
                          icon: Icons.play_arrow_rounded,
                          colors: AppColors.playGradient,
                          onTap: widget.onNext,
                        )
                      else
                        GameButton(
                          label: 'ALL LEVELS DONE!',
                          icon: Icons.grid_view_rounded,
                          colors: AppColors.playGradient,
                          onTap: widget.onLevels,
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: GameButton(
                              label: 'REPLAY',
                              icon: Icons.replay_rounded,
                              colors: AppColors.blueGradient,
                              height: 48,
                              fontSize: 15,
                              onTap: widget.onReplay,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GameButton(
                              label: 'LEVELS',
                              icon: Icons.grid_view_rounded,
                              colors: AppColors.purpleGradient,
                              height: 48,
                              fontSize: 15,
                              onTap: widget.onLevels,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: widget.onHome,
                        icon: const Icon(Icons.home_rounded, color: Colors.white70),
                        label: const Text('Main Menu',
                            style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stat(String label, String value) => Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700)),
        ],
      );
}
