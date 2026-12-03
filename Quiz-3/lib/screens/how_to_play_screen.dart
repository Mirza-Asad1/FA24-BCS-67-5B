import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../widgets/game_button.dart';
import '../widgets/glass_tube.dart';
import '../widgets/screen_shell.dart';

class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key});

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pc = PageController();
  int _page = 0;
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pc.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _page1(),
      _page2(),
      _page3(),
      _page4(),
    ];
    final last = _page == pages.length - 1;
    return ScreenShell(
      title: 'HOW TO PLAY',
      child: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _pc,
              onPageChanged: (i) => setState(() => _page = i),
              children: pages,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(pages.length, (i) {
              final on = i == _page;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: on ? 26 : 9,
                height: 9,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: on ? AppColors.gold : Colors.white30,
                ),
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 22),
            child: GameButton(
              label: last ? 'GOT IT!' : 'NEXT',
              icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
              colors: last ? AppColors.playGradient : AppColors.orangeGradient,
              onTap: () {
                if (last) {
                  Navigator.of(context).maybePop();
                } else {
                  _pc.nextPage(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _frame(String title, Widget art, List<Widget> lines) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
      child: Column(
        children: [
          Container(
            height: 210,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.07),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white24),
            ),
            child: Center(child: art),
          ),
          const SizedBox(height: 18),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          ...lines,
        ],
      ),
    );
  }

  Widget _line(IconData icon, Color color, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.35)),
            ),
          ],
        ),
      );

  // 1 - goal
  Widget _page1() => _frame(
        'The Goal',
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: const [
            MiniTube(colorIds: [0, 0, 0, 0], width: 40),
            MiniTube(colorIds: [1, 1, 1, 1], width: 40),
            MiniTube(colorIds: [2, 2, 2, 2], width: 40),
            MiniTube(colorIds: [], width: 40),
          ],
        ),
        [
          _line(Icons.flag_rounded, AppColors.gold,
              'Sort the liquid so every tube contains only ONE color.'),
          _line(Icons.layers_rounded, AppColors.sky,
              'Each tube holds up to 4 layers of liquid.'),
          _line(Icons.lock_open_rounded, AppColors.mint,
              'Finish a level to unlock the next one and earn up to 3 stars.'),
        ],
      );

  // 2 - select & pour
  Widget _page2() => _frame(
        'Tap to Pour',
        AnimatedBuilder(
          animation: _anim,
          builder: (_, __) {
            final v = Curves.easeInOut.transform(_anim.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Transform.translate(
                  offset: Offset(0, -18 * (1 - v)),
                  child: MiniTube(
                    colorIds: const [1, 0, 0],
                    width: 44,
                    glowColor: Colors.white,
                    glow: 0.9,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 60),
                  child: Transform.translate(
                    offset: Offset(10 * v, 0),
                    child: const Icon(Icons.arrow_forward_rounded,
                        color: AppColors.gold, size: 38),
                  ),
                ),
                const MiniTube(colorIds: [3, 0], width: 44),
              ],
            );
          },
        ),
        [
          _line(Icons.touch_app_rounded, AppColors.gold,
              '1. Tap a tube to select it. It lifts up.'),
          _line(Icons.touch_app_outlined, AppColors.pink,
              '2. Tap another tube to pour the top color into it.'),
          _line(Icons.back_hand_rounded, AppColors.sky,
              'Tap the selected tube again to deselect it.'),
        ],
      );

  // 3 - rules
  Widget _page3() => _frame(
        'Pouring Rules',
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _ruleDemo(const [2, 0], const [3, 0], true),
            _ruleDemo(const [2, 0], const [3, 1], false),
          ],
        ),
        [
          _line(Icons.check_circle_rounded, AppColors.mint,
              'You can only pour onto the same color, or into an empty tube.'),
          _line(Icons.layers_rounded, AppColors.sky,
              'The whole top group of one color moves together.'),
          _line(Icons.cancel_rounded, const Color(0xFFFF6B6B),
              'Full tubes and different colors are rejected.'),
        ],
      );

  Widget _ruleDemo(List<int> a, List<int> b, bool ok) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              MiniTube(colorIds: a, width: 34),
              const SizedBox(width: 8),
              MiniTube(colorIds: b, width: 34),
            ],
          ),
          const SizedBox(height: 8),
          Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
              color: ok ? AppColors.mint : const Color(0xFFFF6B6B), size: 30),
        ],
      );

  // 4 - helpers
  Widget _page4() => _frame(
        'Helpful Tools',
        Wrap(
          spacing: 18,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          children: [
            _tool(Icons.undo_rounded, 'Undo', AppColors.blueGradient),
            _tool(Icons.replay_rounded, 'Restart', AppColors.purpleGradient),
            _tool(Icons.lightbulb_rounded, 'Hint', AppColors.orangeGradient),
            _tool(Icons.add_rounded, 'Add Tube', AppColors.playGradient),
          ],
        ),
        [
          _line(Icons.undo_rounded, AppColors.sky, 'Undo takes back your last move.'),
          _line(Icons.lightbulb_rounded, AppColors.gold, 'Hint highlights a good move for you.'),
          _line(Icons.add_circle_rounded, AppColors.mint,
              'Stuck? Add up to 2 extra empty tubes per level.'),
          _line(Icons.tips_and_updates_rounded, AppColors.pink,
              'Use empty tubes as temporary storage and plan ahead for 3 stars!'),
        ],
      );

  Widget _tool(IconData icon, String label, List<Color> colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
            ),
            border: Border.all(color: Colors.white54, width: 1.4),
            boxShadow: [BoxShadow(color: colors.last.withOpacity(0.5), blurRadius: 12)],
          ),
          child: Icon(icon, color: Colors.white, size: 30),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(
                color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
      ],
    );
  }
}
