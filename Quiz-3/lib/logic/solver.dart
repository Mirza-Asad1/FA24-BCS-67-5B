import 'dart:math' as math;
import 'water_logic.dart';

class _Scored {
  final Move move;
  final int score;
  _Scored(this.move, this.score);
}

/// Depth-first solver with move ordering + memoisation.
/// Used to (1) prove generated levels are solvable, (2) compute a par move
/// count for star ratings and (3) power the Hint button.
class Solver {
  Solver({this.nodeLimit = 30000, this.noise});

  final int nodeLimit;
  final math.Random? noise;
  int _nodes = 0;
  final Set<String> _visited = {};

  /// Returns a list of moves that solves [start], or null if none was found
  /// inside the node budget.
  List<Move>? solve(Board start) {
    _nodes = 0;
    _visited.clear();
    final b = Board.copy(start);
    final path = <Move>[];
    return _dfs(b, path) ? path : null;
  }

  bool _dfs(Board b, List<Move> path) {
    if (b.isSolved) return true;
    if (++_nodes > nodeLimit) return false;
    if (!_visited.add(b.key)) return false;
    final moves = _ordered(b);
    for (final m in moves) {
      b.apply(m);
      path.add(m);
      if (_dfs(b, path)) return true;
      path.removeLast();
      b.undoMove(m);
    }
    return false;
  }

  List<Move> _ordered(Board b) {
    final list = <_Scored>[];
    for (final s in _collect(b)) {
      list.add(_Scored(
        s.move,
        s.score + (noise == null ? 0 : noise!.nextInt(25)),
      ));
    }
    list.sort((a, c) => c.score.compareTo(a.score));
    return list.map((e) => e.move).toList();
  }

  static List<_Scored> _collect(Board b) {
    final list = <_Scored>[];
    final n = b.tubeCount;
    for (int i = 0; i < n; i++) {
      if (b.isEmpty(i) || b.isComplete(i)) continue;
      final mono = b.isMono(i);
      for (int j = 0; j < n; j++) {
        if (i == j) continue;
        final amt = b.pourAmount(i, j);
        if (amt == 0) continue;
        final destEmpty = b.isEmpty(j);
        if (destEmpty && mono) continue; // pointless shuffle
        int score = 0;
        if (!destEmpty) score += 100 + amt * 10;
        if (amt == b.tubes[i].length) score += 30; // empties the source
        if (!destEmpty && b.tubes[j].length + amt == b.capacity && b.isMono(j)) {
          score += 60; // completes a tube
        }
        list.add(_Scored(Move(i, j, amt), score));
      }
    }
    return list;
  }

  /// Every sensible move from [b], best first. Empty list == stuck.
  static List<Move> legalMoves(Board b) {
    final list = _collect(b);
    list.sort((a, c) => c.score.compareTo(a.score));
    return list.map((e) => e.move).toList();
  }
}
