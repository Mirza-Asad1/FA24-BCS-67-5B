import 'dart:math' as math;

/// A pour from tube [from] into tube [to] moving [count] liquid units.
class Move {
  final int from;
  final int to;
  final int count;
  const Move(this.from, this.to, this.count);

  List<int> toJson() => [from, to, count];
  factory Move.fromJson(List<dynamic> j) =>
      Move(j[0] as int, j[1] as int, j[2] as int);

  @override
  String toString() => 'Move($from -> $to x$count)';
}

enum InvalidReason { sameTube, emptySource, colorMismatch, destinationFull }

/// Pure game-state: a list of tubes (bottom -> top) holding colour ids.
class Board {
  final int capacity;
  final List<List<int>> tubes;

  Board(this.capacity, this.tubes);

  factory Board.copy(Board o) => Board(
        o.capacity,
        o.tubes.map((t) => List<int>.from(t)).toList(),
      );

  static List<List<int>> cloneTubes(List<List<int>> t) =>
      t.map((e) => List<int>.from(e)).toList();

  int get tubeCount => tubes.length;

  bool isEmpty(int i) => tubes[i].isEmpty;

  int topColor(int i) => tubes[i].isEmpty ? -1 : tubes[i].last;

  /// Length of the top continuous group of the same colour.
  int topRun(int i) {
    final t = tubes[i];
    if (t.isEmpty) return 0;
    int n = 1;
    for (int k = t.length - 2; k >= 0 && t[k] == t.last; k--) {
      n++;
    }
    return n;
  }

  int freeSpace(int i) => capacity - tubes[i].length;

  /// Tube holds only one colour (may be partially filled).
  bool isMono(int i) {
    final t = tubes[i];
    if (t.isEmpty) return true;
    for (final c in t) {
      if (c != t.first) return false;
    }
    return true;
  }

  /// Tube is completely full with a single colour.
  bool isComplete(int i) => tubes[i].length == capacity && isMono(i);

  /// Puzzle solved: every non-empty tube is full and single-coloured.
  bool get isSolved {
    for (int i = 0; i < tubes.length; i++) {
      if (tubes[i].isNotEmpty && !isComplete(i)) return false;
    }
    return true;
  }

  /// Units that would move if pouring [from] -> [to]; 0 when invalid.
  int pourAmount(int from, int to) {
    if (from == to) return 0;
    final src = tubes[from];
    final dst = tubes[to];
    if (src.isEmpty) return 0;
    final free = capacity - dst.length;
    if (free <= 0) return 0;
    if (dst.isNotEmpty && dst.last != src.last) return 0;
    return math.min(topRun(from), free);
  }

  InvalidReason? invalidReason(int from, int to) {
    if (from == to) return InvalidReason.sameTube;
    if (tubes[from].isEmpty) return InvalidReason.emptySource;
    if (capacity - tubes[to].length <= 0) return InvalidReason.destinationFull;
    if (tubes[to].isNotEmpty && tubes[to].last != tubes[from].last) {
      return InvalidReason.colorMismatch;
    }
    return null;
  }

  void apply(Move m) {
    final src = tubes[m.from];
    final color = src.last;
    for (int k = 0; k < m.count; k++) {
      src.removeLast();
      tubes[m.to].add(color);
    }
  }

  void undoMove(Move m) {
    final dst = tubes[m.to];
    final color = dst.last;
    for (int k = 0; k < m.count; k++) {
      dst.removeLast();
      tubes[m.from].add(color);
    }
  }

  /// Canonical key (tube order independent) used by the solver.
  String get key {
    final parts = tubes
        .map((t) => String.fromCharCodes(t.map((c) => c + 65)))
        .toList()
      ..sort();
    return parts.join('|');
  }
}

/// A liquid layer prepared for rendering (units may be fractional while pouring).
class LiquidLayerData {
  final int colorId;
  final double units;
  const LiquidLayerData(this.colorId, this.units);
}

/// Builds merged render layers from a tube. [removeTop] trims liquid from the
/// top (pouring out) and [addColor]/[add] appends liquid (pouring in).
List<LiquidLayerData> buildLayerData(
  List<int> tube, {
  double removeTop = 0,
  int addColor = -1,
  double add = 0,
}) {
  final out = <LiquidLayerData>[];
  void push(int id, double amt) {
    if (amt <= 0.0001) return;
    if (out.isNotEmpty && out.last.colorId == id) {
      out[out.length - 1] = LiquidLayerData(id, out.last.units + amt);
    } else {
      out.add(LiquidLayerData(id, amt));
    }
  }

  final total = tube.length - removeTop;
  for (int i = 0; i < tube.length; i++) {
    push(tube[i], (total - i).clamp(0.0, 1.0).toDouble());
  }
  if (addColor >= 0) push(addColor, add);
  return out;
}
