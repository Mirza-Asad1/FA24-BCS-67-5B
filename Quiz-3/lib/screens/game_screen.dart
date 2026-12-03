import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/game_colors.dart';
import '../core/transitions.dart';
import '../logic/level_manager.dart';
import '../logic/water_logic.dart';
import '../providers/game_provider.dart';
import '../services/sound_manager.dart';
import '../widgets/animated_background.dart';
import '../widgets/dialogs.dart';
import '../widgets/game_button.dart';
import '../widgets/glass_tube.dart';
import '../widgets/pause_menu.dart';
import '../widgets/pour_animation.dart';
import '../widgets/stage_layout.dart';
import '../widgets/win_overlay.dart';
import 'level_select_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level, this.resume = true});
  final int level;
  final bool resume;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  late final GameProvider _gp;
  late final SoundManager _sound;

  late final AnimationController _pourCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final AnimationController _shakeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  late final AnimationController _settleCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  PourAnimation? _pour;
  int _shakeIndex = -1;
  int _settleIndex = -1;
  StageLayout? _layout;
  double _stageWidth = 360;
  bool _winVisible = false;
  Timer? _winTimer;

  @override
  void initState() {
    super.initState();
    _gp = context.read<GameProvider>();
    _sound = context.read<SoundManager>();
    _gp.markNotReady();
    _sound.playMusic(MusicTrack.game);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _gp.loadLevel(widget.level, resume: widget.resume);
    });
  }

  @override
  void dispose() {
    _winTimer?.cancel();
    _sound.stopPour();
    _sound.playMusic(MusicTrack.menu);
    _pourCtrl.dispose();
    _shakeCtrl.dispose();
    _settleCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ input
  Future<void> _onTube(int i) async {
    final r = _gp.tap(i);
    switch (r.outcome) {
      case TapOutcome.selected:
        _sound.select();
        break;
      case TapOutcome.deselected:
        _sound.deselect();
        break;
      case TapOutcome.invalid:
        _sound.invalid();
        _shake(i);
        if (r.message != null) _toast(r.message!, Icons.block_rounded);
        break;
      case TapOutcome.pour:
        await _runPour(r.move!);
        break;
      case TapOutcome.ignored:
        break;
    }
  }

  void _shake(int i) {
    setState(() => _shakeIndex = i);
    _shakeCtrl.forward(from: 0);
  }

  void _toast(String msg, IconData icon) {
    if (!mounted) return;
    showToast(context, msg, icon: icon, bottom: 120);
  }

  Future<void> _runPour(Move m) async {
    final layout = _layout;
    if (layout == null) {
      _gp.commitMove(m);
      return;
    }
    final colorId = _gp.board.tubes[m.from].last;
    final pour = PourAnimation(
      from: m.from,
      to: m.to,
      fromRect: layout.rects[m.from],
      toRect: layout.rects[m.to],
      count: m.count,
      colorId: colorId,
      lift: layout.lift,
      stageWidth: _stageWidth,
    );
    setState(() => _pour = pour);
    _pourCtrl.duration = PourAnimation.durationFor(m.count);
    _sound.pour();
    await _pourCtrl.forward(from: 0);
    _sound.stopPour();
    if (!mounted) return;

    final completedTube = _gp.commitMove(m);
    setState(() {
      _pour = null;
      _settleIndex = m.to;
    });
    _settleCtrl.forward(from: 0);

    if (_gp.solved) {
      _winTimer?.cancel();
      _winTimer = Timer(const Duration(milliseconds: 750), () {
        if (!mounted) return;
        _sound.win();
        setState(() => _winVisible = true);
      });
    } else {
      if (completedTube) _sound.tubeComplete();
      if (_gp.stuck) {
        _toast('No more moves! Try Undo or Add Tube', Icons.warning_amber_rounded);
      }
    }
  }

  // ------------------------------------------------------------ controls
  void _undo() {
    if (_gp.busy) return;
    if (_gp.undo()) {
      _sound.deselect();
    } else {
      _sound.invalid();
    }
  }

  Future<void> _restart() async {
    if (_gp.busy) return;
    if (_gp.moves > 0) {
      final ok = await showConfirmDialog(
        context,
        title: 'Restart Level?',
        message: 'The puzzle will return to its starting arrangement.',
        confirmLabel: 'Restart',
        icon: Icons.replay_rounded,
      );
      if (ok != true || !mounted) return;
    }
    _winTimer?.cancel();
    setState(() => _winVisible = false);
    _gp.restart();
  }

  void _hint() {
    if (_gp.busy) return;
    if (_gp.showHint()) {
      _sound.select();
    } else {
      _sound.invalid();
      _toast('No moves available. Undo or add a tube!', Icons.lightbulb_outline_rounded);
    }
  }

  void _addTube() {
    if (_gp.busy) return;
    if (_gp.addTube()) {
      _sound.tubeComplete();
      _toast('Extra tube added', Icons.add_circle_rounded);
    } else {
      _sound.invalid();
      _toast('No extra tubes left for this level', Icons.block_rounded);
    }
  }

  Future<void> _pause() async {
    if (_gp.busy) return;
    _gp.setPaused(true);
    final result = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'pause',
      barrierColor: Colors.black.withOpacity(0.65),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => const PauseMenu(),
      transitionBuilder: (_, anim, __, child) {
        final c = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween<double>(begin: 0.85, end: 1).animate(c), child: child),
        );
      },
    );
    _gp.setPaused(false);
    if (!mounted) return;
    if (result == 'restart') {
      _winTimer?.cancel();
      setState(() => _winVisible = false);
      _gp.restart();
    } else if (result == 'home') {
      _goHome();
    }
  }

  void _goHome() => Navigator.of(context).popUntil((r) => r.isFirst);

  void _goLevels() => Navigator.of(context).pushAndRemoveUntil(
        fadeSlideRoute(const LevelSelectScreen()),
        (r) => r.isFirst,
      );

  void _next() {
    setState(() {
      _winVisible = false;
      _pour = null;
    });
    _gp.loadLevel(_gp.level + 1, resume: false);
  }

  void _replay() {
    setState(() => _winVisible = false);
    _gp.restart();
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<GameProvider>(
        builder: (context, gp, _) {
          final ready = gp.ready;
          return Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBackground(
                child: SafeArea(
                  child: !ready
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.white70),
                        )
                      : Column(
                          children: [
                            _TopBar(
                              level: gp.level,
                              moves: gp.moves,
                              best: gp.best,
                              goal: LevelManager.threeStarLimit(gp.par),
                              onHome: _goHome,
                              onPause: _pause,
                            ),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (ctx, c) => _buildStage(gp, c),
                              ),
                            ),
                            _BottomBar(
                              canUndo: gp.history.isNotEmpty && !gp.busy,
                              extraLeft: gp.extraLeft,
                              onUndo: _undo,
                              onRestart: _restart,
                              onHint: _hint,
                              onAddTube: _addTube,
                            ),
                          ],
                        ),
                ),
              ),
              if (ready && gp.solved && _winVisible)
                Positioned.fill(
                  child: WinOverlay(
                    key: ValueKey('win-${gp.level}'),
                    level: gp.level,
                    moves: gp.moves,
                    stars: gp.stars,
                    par: gp.par,
                    best: gp.best,
                    newBest: gp.newBest,
                    hasNext: gp.hasNextLevel,
                    onNext: _next,
                    onReplay: _replay,
                    onHome: _goHome,
                    onLevels: _goLevels,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStage(GameProvider gp, BoxConstraints c) {
    _stageWidth = c.maxWidth;
    final layout = StageLayout.compute(
      Size(c.maxWidth, c.maxHeight),
      gp.board.tubeCount,
      gp.board.capacity,
    );
    _layout = layout;

    final listenables = <Listenable>[_pourCtrl, _shakeCtrl, _settleCtrl];
    if (gp.hintFrom != -1) listenables.add(_pulseCtrl);

    return SizedBox(
      width: c.maxWidth,
      height: c.maxHeight,
      child: AnimatedBuilder(
        animation: Listenable.merge(listenables),
        builder: (context, _) {
          final pour = _pour;
          final frame = pour?.frameAt(_pourCtrl.value);
          final children = <Widget>[];

          // Soft contact shadows.
          for (final r in layout.rects) {
            children.add(Positioned(
              left: r.left - r.width * 0.1,
              top: r.bottom - r.width * 0.08,
              width: r.width * 1.2,
              height: r.width * 0.28,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.elliptical(r.width * 0.6, r.width * 0.14)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.35),
                        blurRadius: 10,
                        spreadRadius: -2,
                      ),
                    ],
                  ),
                ),
              ),
            ));
          }

          for (int i = 0; i < gp.board.tubeCount; i++) {
            if (pour != null && pour.from == i) continue;
            children.add(_tubeWidget(i, gp, layout, pour, frame));
          }

          if (pour != null && frame != null) {
            children.add(_pouringTube(gp, layout, pour, frame));
            final destRect = layout.rects[pour.to];
            final inter = TubeGeometry.interior(destRect.width, destRect.height);
            final fillUnits = gp.board.tubes[pour.to].length + frame.poured;
            final surfaceY = destRect.top +
                inter.bottom -
                (fillUnits / gp.board.capacity) * inter.height;
            children.add(Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: PourStreamPainter(
                    frame: frame,
                    color: pour.color,
                    targetY: surfaceY,
                    destRect: destRect,
                    time: _pourCtrl.value,
                  ),
                ),
              ),
            ));
          }

          return Stack(clipBehavior: Clip.none, children: children);
        },
      ),
    );
  }

  Widget _tubeWidget(
    int i,
    GameProvider gp,
    StageLayout L,
    PourAnimation? pour,
    PourFrame? frame,
  ) {
    final r = L.rects[i];
    final tube = gp.board.tubes[i];
    final pr = pour;
    final fr = frame;
    final isDest = pr != null && fr != null && pr.to == i;
    final layers = (pr != null && fr != null && isDest)
        ? buildLayerData(tube, addColor: pr.colorId, add: fr.poured)
        : buildLayerData(tube);

    final selected = gp.selected == i;
    Color? glowColor;
    double glow = 0;
    if (selected) {
      glowColor = Colors.white;
      glow = 0.9;
    } else if (gp.hintFrom == i) {
      glowColor = AppColors.mint;
      glow = 0.55 + 0.45 * _pulseCtrl.value;
    } else if (gp.hintTo == i) {
      glowColor = AppColors.gold;
      glow = 0.55 + 0.45 * _pulseCtrl.value;
    } else if (pr != null && fr != null && isDest) {
      glowColor = LiquidPalette.of(pr.colorId);
      glow = 0.6 * fr.stream;
    }

    double dx = 0;
    if (_shakeIndex == i && _shakeCtrl.isAnimating) {
      final v = _shakeCtrl.value;
      dx = math.sin(v * math.pi * 6) * (1 - v) * r.width * 0.14;
      if (!selected) {
        glowColor = const Color(0xFFFF4D6D);
        glow = 1 - v;
      }
    }

    double wave = 0;
    double phase = 0;
    if (pr != null && fr != null && isDest) {
      wave = fr.stream * r.width * 0.03;
      phase = _pourCtrl.value * 60;
    } else if (_settleIndex == i && _settleCtrl.isAnimating) {
      final v = _settleCtrl.value;
      wave = (1 - v) * (1 - v) * r.width * 0.07;
      phase = v * 16 * math.pi;
    }

    final complete = gp.board.isComplete(i);

    return Positioned(
      left: r.left,
      top: r.top,
      width: r.width,
      height: r.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onTube(i),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: selected ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          builder: (_, lift, child) => Transform.translate(
            offset: Offset(dx, -L.lift * lift),
            child: Transform.scale(scale: 1 + 0.05 * lift, child: child),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: complete ? 1.0 : 0.0),
            duration: const Duration(milliseconds: 650),
            curve: Curves.bounceOut,
            builder: (_, capT, __) => TubeView(
              layers: layers,
              capacity: gp.board.capacity,
              width: r.width,
              height: r.height,
              glowColor: glowColor,
              glow: glow,
              capT: capT,
              wave: wave,
              wavePhase: phase,
            ),
          ),
        ),
      ),
    );
  }

  Widget _pouringTube(
    GameProvider gp,
    StageLayout L,
    PourAnimation pour,
    PourFrame frame,
  ) {
    final w = L.tubeW;
    final h = L.tubeH;
    final layers = buildLayerData(
      gp.board.tubes[pour.from],
      removeTop: frame.poured,
    );
    return Positioned(
      left: frame.center.dx - w / 2,
      top: frame.center.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Transform.scale(
          scale: frame.scale,
          child: Transform.rotate(
            angle: frame.angle,
            child: TubeView(
              layers: layers,
              capacity: gp.board.capacity,
              width: w,
              height: h,
              tilt: frame.angle,
            ),
          ),
        ),
      ),
    );
  }
}

// ====================================================================
// Top bar
// ====================================================================
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.level,
    required this.moves,
    required this.best,
    required this.goal,
    required this.onHome,
    required this.onPause,
  });

  final int level;
  final int moves;
  final int? best;
  final int goal;
  final VoidCallback onHome;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Row(
        children: [
          RoundIconButton(icon: Icons.home_rounded, onTap: onHome),
          Expanded(
            child: Column(
              children: [
                ShaderMask(
                  shaderCallback: (r) => const LinearGradient(
                    colors: [Color(0xFFFFE08A), Color(0xFFFF8FC7)],
                  ).createShader(r),
                  child: Text(
                    'LEVEL $level',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Pill(icon: Icons.touch_app_rounded, label: 'Moves', value: '$moves'),
                    const SizedBox(width: 6),
                    _Pill(
                        icon: Icons.emoji_events_rounded,
                        label: 'Best',
                        value: best == null ? '-' : '$best'),
                    const SizedBox(width: 6),
                    _Pill(icon: Icons.star_rounded, label: '3★', value: '≤$goal'),
                  ],
                ),
              ],
            ),
          ),
          RoundIconButton(icon: Icons.pause_rounded, onTap: onPause),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.gold),
          const SizedBox(width: 3),
          Text('$label ',
              style: const TextStyle(color: Colors.white60, fontSize: 10.5, fontWeight: FontWeight.w700)),
          Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

// ====================================================================
// Bottom control bar
// ====================================================================
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.canUndo,
    required this.extraLeft,
    required this.onUndo,
    required this.onRestart,
    required this.onHint,
    required this.onAddTube,
  });

  final bool canUndo;
  final int extraLeft;
  final VoidCallback onUndo;
  final VoidCallback onRestart;
  final VoidCallback onHint;
  final VoidCallback onAddTube;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.09),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ControlButton(
            icon: Icons.undo_rounded,
            label: 'Undo',
            colors: AppColors.blueGradient,
            enabled: canUndo,
            onTap: onUndo,
          ),
          _ControlButton(
            icon: Icons.replay_rounded,
            label: 'Restart',
            colors: AppColors.purpleGradient,
            onTap: onRestart,
          ),
          _ControlButton(
            icon: Icons.lightbulb_rounded,
            label: 'Hint',
            colors: AppColors.orangeGradient,
            onTap: onHint,
          ),
          _ControlButton(
            icon: Icons.add_rounded,
            label: 'Add Tube',
            colors: AppColors.playGradient,
            enabled: extraLeft > 0,
            badge: '$extraLeft',
            onTap: onAddTube,
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatefulWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onTap,
    this.enabled = true,
    this.badge,
  });

  final IconData icon;
  final String label;
  final List<Color> colors;
  final VoidCallback onTap;
  final bool enabled;
  final String? badge;

  @override
  State<_ControlButton> createState() => _ControlButtonState();
}

class _ControlButtonState extends State<_ControlButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.enabled ? widget.colors : AppColors.greyGradient;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: const Duration(milliseconds: 90),
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: colors,
                      ),
                      border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.4),
                      boxShadow: [
                        BoxShadow(
                          color: colors.last.withOpacity(widget.enabled ? 0.5 : 0.15),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(widget.icon,
                        color: Colors.white.withOpacity(widget.enabled ? 1 : 0.5), size: 28),
                  ),
                  if (widget.badge != null)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.enabled ? AppColors.pink : Colors.grey.shade700,
                          border: Border.all(color: Colors.white, width: 1.4),
                        ),
                        child: Text(
                          widget.badge!,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                widget.label,
                style: TextStyle(
                  color: Colors.white.withOpacity(widget.enabled ? 0.9 : 0.45),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
