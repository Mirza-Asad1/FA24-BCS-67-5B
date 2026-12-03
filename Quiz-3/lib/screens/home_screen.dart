import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/transitions.dart';
import '../providers/progress_provider.dart';
import '../services/sound_manager.dart';
import '../widgets/animated_background.dart';
import '../widgets/dialogs.dart';
import '../widgets/game_button.dart';
import '../widgets/glass_tube.dart';
import 'achievements_screen.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'level_select_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..forward();
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  late final List<Animation<double>> _stag = List.generate(8, (i) {
    final a = (0.07 * i).clamp(0.0, 0.6).toDouble();
    final b = (a + 0.4).clamp(0.0, 1.0).toDouble();
    return CurvedAnimation(parent: _intro, curve: Interval(a, b, curve: Curves.easeOutCubic));
  });

  static const List<List<int>> _decor = [
    [1, 0, 2],
    [5, 6, 4, 7],
    [3, 2],
    [4, 7, 5, 6],
    [0, 1, 3],
  ];

  @override
  void initState() {
    super.initState();
    final sound = context.read<SoundManager>();
    WidgetsBinding.instance.addPostFrameCallback((_) => sound.playMusic(MusicTrack.menu));
  }

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    super.dispose();
  }

  Widget _in(int i, Widget child) => FadeTransition(
        opacity: _stag[i],
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(_stag[i]),
          child: child,
        ),
      );

  Future<void> _exit() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Exit Game?',
      message: 'Your progress is saved automatically.\nSee you soon!',
      confirmLabel: 'Exit',
      cancelLabel: 'Stay',
      icon: Icons.exit_to_app_rounded,
    );
    if (ok == true) SystemNavigator.pop();
  }

  void _go(Widget page) => Navigator.of(context).push(fadeSlideRoute(page));

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<ProgressProvider>();
    final hasProgress = progress.hasProgress;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        body: AnimatedBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _in(0, _title()),
                      const SizedBox(height: 18),
                      _in(1, _tubes()),
                      const SizedBox(height: 22),
                      _in(
                        2,
                        GameButton(
                          label: hasProgress ? 'CONTINUE  •  LEVEL ${progress.currentLevel}' : 'PLAY GAME',
                          icon: Icons.play_arrow_rounded,
                          colors: AppColors.playGradient,
                          height: 64,
                          fontSize: 20,
                          onTap: () => _go(GameScreen(level: progress.currentLevel)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _in(
                        3,
                        GameButton(
                          label: 'LEVEL SELECTION',
                          icon: Icons.grid_view_rounded,
                          colors: AppColors.orangeGradient,
                          onTap: () => _go(const LevelSelectScreen()),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _in(
                        4,
                        Row(
                          children: [
                            Expanded(
                              child: GameButton(
                                label: 'ACHIEVE',
                                icon: Icons.emoji_events_rounded,
                                colors: AppColors.pinkGradient,
                                height: 52,
                                fontSize: 15,
                                onTap: () => _go(const AchievementsScreen()),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GameButton(
                                label: 'SETTINGS',
                                icon: Icons.settings_rounded,
                                colors: AppColors.blueGradient,
                                height: 52,
                                fontSize: 15,
                                onTap: () => _go(const SettingsScreen()),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _in(
                        5,
                        Row(
                          children: [
                            Expanded(
                              child: GameButton(
                                label: 'HOW TO PLAY',
                                icon: Icons.help_rounded,
                                colors: AppColors.purpleGradient,
                                height: 52,
                                fontSize: 14,
                                onTap: () => _go(const HowToPlayScreen()),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GameButton(
                                label: 'EXIT',
                                icon: Icons.power_settings_new_rounded,
                                colors: AppColors.redGradient,
                                height: 52,
                                fontSize: 15,
                                onTap: _exit,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _in(
                        6,
                        Text(
                          '★ ${progress.totalStars} / ${progress.maxStars}      •      ${progress.completedCount} levels cleared',
                          style: const TextStyle(color: Colors.white60, fontSize: 13, letterSpacing: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _title() {
    return AnimatedBuilder(
      animation: _float,
      builder: (_, __) {
        final s = 1 + 0.018 * math.sin(_float.value * 2 * math.pi);
        return Transform.scale(
          scale: s,
          child: Column(
            children: [
              ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  colors: [Color(0xFFFFE08A), Color(0xFFFF8FC7)],
                ).createShader(r),
                child: const Text(
                  'COLOR',
                  style: TextStyle(
                    fontSize: 24,
                    letterSpacing: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    'WATER SORT',
                    style: TextStyle(
                      fontSize: 46,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 7
                        ..color = const Color(0xFF3A1480),
                    ),
                  ),
                  ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, Color(0xFF9FE9FF)],
                    ).createShader(r),
                    child: const Text(
                      'WATER SORT',
                      style: TextStyle(
                        fontSize: 46,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const Text(
                'P U Z Z L E',
                style: TextStyle(color: Colors.white60, fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tubes() {
    return SizedBox(
      height: 150,
      child: AnimatedBuilder(
        animation: _float,
        builder: (_, __) {
          final v = _float.value;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(_decor.length, (i) {
              final bob = math.sin(v * 2 * math.pi + i * 0.9) * 6;
              return Transform.translate(
                offset: Offset(0, bob - (i == 2 ? 8 : 0)),
                child: MiniTube(
                  colorIds: _decor[i],
                  width: 38,
                  wave: 1.5,
                  wavePhase: v * 2 * math.pi * 3 + i,
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
