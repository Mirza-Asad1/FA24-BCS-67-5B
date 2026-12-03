import 'dart:async';
import 'package:flutter/foundation.dart';
import '../logic/level_manager.dart';
import '../logic/solver.dart';
import '../logic/water_logic.dart';
import '../services/sound_manager.dart';
import 'progress_provider.dart';

enum TapOutcome { selected, deselected, invalid, pour, ignored }

class TapResult {
  final TapOutcome outcome;
  final Move? move;
  final String? message;
  const TapResult(this.outcome, {this.move, this.message});
}

/// All gameplay state: board, selection, history (undo), hints, saving.
class GameProvider extends ChangeNotifier {
  GameProvider(this._progress, this._sound);

  final ProgressProvider _progress;
  // ignore: unused_field
  final SoundManager _sound;

  static const int maxExtraTubes = 2;

  bool ready = false;
  int level = 1;
  late Board board;
  List<List<int>> _initial = [];
  final List<Move> history = [];
  int selected = -1;
  bool busy = false;
  bool paused = false;
  bool solved = false;
  bool stuck = false;
  bool newBest = false;
  int stars = 0;
  int par = 0;
  int extraUsed = 0;
  int hintFrom = -1;
  int hintTo = -1;
  Timer? _hintTimer;

  int get moves => history.length;
  int get extraLeft => maxExtraTubes - extraUsed;
  int? get best => _progress.bestMoves[level];
  bool get hasNextLevel => level < LevelManager.totalLevels;

  /// Called before the screen is shown so stale state is never displayed.
  void markNotReady() => ready = false;

  // ------------------------------------------------------------ loading
  void loadLevel(int lvl, {bool resume = true}) {
    _hintTimer?.cancel();
    final data = LevelManager.generate(lvl);
    level = lvl;
    par = data.par;
    _initial = Board.cloneTubes(data.tubes);
    board = Board(data.capacity, Board.cloneTubes(data.tubes));
    history.clear();
    selected = -1;
    busy = false;
    paused = false;
    solved = false;
    stuck = false;
    newBest = false;
    stars = 0;
    extraUsed = 0;
    hintFrom = hintTo = -1;

    if (resume) _tryRestore(lvl);

    _progress.setCurrentLevel(lvl);
    ready = true;
    _persist();
    notifyListeners();
  }

  void _tryRestore(int lvl) {
    final s = _progress.savedGame;
    if (s == null || s['level'] != lvl) return;
    try {
      final tubes = (s['tubes'] as List)
          .map((t) => (t as List).map((e) => e as int).toList())
          .toList();
      final hist = (s['history'] as List)
          .map((m) => Move.fromJson(m as List))
          .toList();
      board = Board(board.capacity, tubes);
      history
        ..clear()
        ..addAll(hist);
      extraUsed = (s['extra'] as int?) ?? 0;
      if (board.isSolved) {
        // A finished game should never be restored mid-win.
        board = Board(board.capacity, Board.cloneTubes(_initial));
        history.clear();
        extraUsed = 0;
      }
    } catch (_) {
      board = Board(board.capacity, Board.cloneTubes(_initial));
      history.clear();
      extraUsed = 0;
    }
  }

  void _persist() {
    if (!ready || solved) return;
    _progress.saveGame({
      'level': level,
      'tubes': board.tubes,
      'history': history.map((m) => m.toJson()).toList(),
      'extra': extraUsed,
    });
  }

  // ------------------------------------------------------------ input
  TapResult tap(int i) {
    if (!ready || busy || paused || solved) {
      return const TapResult(TapOutcome.ignored);
    }
    clearHint(notify: false);

    if (selected == -1) {
      if (board.isEmpty(i)) {
        return const TapResult(TapOutcome.invalid, message: 'This tube is empty');
      }
      if (board.isComplete(i)) {
        return const TapResult(TapOutcome.invalid, message: 'Already sorted!');
      }
      selected = i;
      notifyListeners();
      return const TapResult(TapOutcome.selected);
    }

    if (selected == i) {
      selected = -1;
      notifyListeners();
      return const TapResult(TapOutcome.deselected);
    }

    final amount = board.pourAmount(selected, i);
    if (amount == 0) {
      final reason = board.invalidReason(selected, i);
      final msg = reason == InvalidReason.destinationFull
          ? 'That tube is full'
          : "Colors don't match";
      return TapResult(TapOutcome.invalid, message: msg);
    }

    busy = true;
    notifyListeners();
    return TapResult(TapOutcome.pour, move: Move(selected, i, amount));
  }

  /// Applies a pour once its animation has finished.
  /// Returns true when the destination tube just became complete.
  bool commitMove(Move m) {
    board.apply(m);
    history.add(m);
    selected = -1;
    busy = false;
    final completedTube = board.isComplete(m.to);

    if (board.isSolved) {
      solved = true;
      stuck = false;
      stars = LevelManager.starsFor(moves, par);
      newBest = _progress.recordCompletion(level, moves, stars);
      _progress.clearSavedGame();
    } else {
      stuck = Solver.legalMoves(board).isEmpty;
      _persist();
    }
    notifyListeners();
    return completedTube;
  }

  // ------------------------------------------------------------ controls
  bool undo() {
    if (busy || paused || solved || history.isEmpty) return false;
    final m = history.removeLast();
    board.undoMove(m);
    selected = -1;
    stuck = false;
    clearHint(notify: false);
    _persist();
    notifyListeners();
    return true;
  }

  void restart() {
    _hintTimer?.cancel();
    board = Board(board.capacity, Board.cloneTubes(_initial));
    history.clear();
    selected = -1;
    busy = false;
    solved = false;
    stuck = false;
    newBest = false;
    stars = 0;
    extraUsed = 0;
    hintFrom = hintTo = -1;
    _persist();
    notifyListeners();
  }

  bool addTube() {
    if (busy || paused || solved || extraUsed >= maxExtraTubes) return false;
    board.tubes.add(<int>[]);
    extraUsed++;
    stuck = false;
    _persist();
    notifyListeners();
    return true;
  }

  /// Highlights a good move. Returns false when no move exists.
  bool showHint() {
    if (busy || paused || solved) return false;
    Move? move;
    final path = Solver(nodeLimit: 40000).solve(board);
    if (path != null && path.isNotEmpty) {
      move = path.first;
    } else {
      final fallback = Solver.legalMoves(board);
      if (fallback.isNotEmpty) move = fallback.first;
    }
    if (move == null) return false;
    selected = -1;
    hintFrom = move.from;
    hintTo = move.to;
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 2800), clearHint);
    notifyListeners();
    return true;
  }

  void clearHint({bool notify = true}) {
    _hintTimer?.cancel();
    if (hintFrom == -1 && hintTo == -1) return;
    hintFrom = hintTo = -1;
    if (notify) notifyListeners();
  }

  void setPaused(bool v) {
    paused = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    super.dispose();
  }
}
