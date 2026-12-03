import 'dart:math' as math;
import 'solver.dart';
import 'water_logic.dart';

class LevelData {
  final int level;
  final int colors;
  final int capacity;
  final int emptyTubes;
  final List<List<int>> tubes;
  final int par;
  const LevelData({
    required this.level,
    required this.colors,
    required this.capacity,
    required this.emptyTubes,
    required this.tubes,
    required this.par,
  });
}

/// Creates deterministic, guaranteed-solvable levels.
class LevelManager {
  static const int totalLevels = 60;
  static const int capacity = 4;
  static final Map<int, LevelData> _cache = {};

  static int colorsFor(int level) => math.min(10, 3 + (level - 1) ~/ 4);
  static int emptyFor(int level) => level <= 2 ? 3 : 2;

  /// Number of moves needed for 3 stars / 2 stars.
  static int threeStarLimit(int par) => par + math.max(2, (par * 0.25).ceil());
  static int twoStarLimit(int par) => par + math.max(5, (par * 0.7).ceil());

  static int starsFor(int moves, int par) {
    if (moves <= threeStarLimit(par)) return 3;
    if (moves <= twoStarLimit(par)) return 2;
    return 1;
  }

  static LevelData generate(int level) {
    final cached = _cache[level];
    if (cached != null) return cached;

    final colors = colorsFor(level);
    final empty = emptyFor(level);

    for (int attempt = 0; attempt < 40; attempt++) {
      final rnd = math.Random(level * 1009 + attempt * 7919 + 17);
      final units = <int>[
        for (int c = 0; c < colors; c++)
          for (int k = 0; k < capacity; k++) c,
      ]..shuffle(rnd);
      final tubes = <List<int>>[
        for (int i = 0; i < colors; i++)
          units.sublist(i * capacity, (i + 1) * capacity),
        for (int i = 0; i < empty; i++) <int>[],
      ];
      final board = Board(capacity, tubes);
      // Reject boards that already contain finished tubes (too easy).
      bool anyDone = false;
      for (int i = 0; i < board.tubeCount; i++) {
        if (board.isComplete(i)) anyDone = true;
      }
      if (anyDone) continue;

      final first = Solver(nodeLimit: 25000).solve(board);
      if (first == null) continue;

      int par = first.length;
      for (int r = 0; r < 4; r++) {
        final sol = Solver(nodeLimit: 8000, noise: math.Random(level * 31 + r))
            .solve(board);
        if (sol != null && sol.length < par) par = sol.length;
      }
      final data = LevelData(
        level: level,
        colors: colors,
        capacity: capacity,
        emptyTubes: empty,
        tubes: Board.cloneTubes(tubes),
        par: par,
      );
      _cache[level] = data;
      return data;
    }

    // Fallback: scramble a solved board with legal reverse pours so the
    // puzzle is solvable by construction.
    final data = _reverseScramble(level, colors, empty);
    _cache[level] = data;
    return data;
  }

  static LevelData _reverseScramble(int level, int colors, int empty) {
    final rnd = math.Random(level * 4421 + 5);
    final board = Board(capacity, [
      for (int c = 0; c < colors; c++) List<int>.filled(capacity, c),
      for (int i = 0; i < empty; i++) <int>[],
    ]);
    int made = 0;
    int guard = 0;
    final target = colors * 8;
    while (made < target && guard < 5000) {
      guard++;
      final d = rnd.nextInt(board.tubeCount);
      if (board.tubes[d].isEmpty) continue;
      final color = board.tubes[d].last;
      final run = board.topRun(d);
      final k = 1 + rnd.nextInt(run);
      final remaining = board.tubes[d].length - k;
      // After removal the destination must be empty or end in the same
      // colour so that the forward move stays legal.
      if (remaining > 0 && board.tubes[d][remaining - 1] != color) continue;
      final s = rnd.nextInt(board.tubeCount);
      if (s == d || board.freeSpace(s) < k) continue;
      // Keep the forward move an exact reversal (no longer top run).
      if (board.tubes[s].isNotEmpty && board.tubes[s].last == color) continue;
      for (int i = 0; i < k; i++) {
        board.tubes[d].removeLast();
        board.tubes[s].add(color);
      }
      made++;
    }
    return LevelData(
      level: level,
      colors: colors,
      capacity: capacity,
      emptyTubes: empty,
      tubes: Board.cloneTubes(board.tubes),
      par: math.max(colors, made),
    );
  }
}
