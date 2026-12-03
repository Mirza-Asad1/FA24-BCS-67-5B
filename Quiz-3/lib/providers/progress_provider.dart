import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../logic/level_manager.dart';
import '../services/storage_service.dart';

/// Player progress + settings, persisted with SharedPreferences.
class ProgressProvider extends ChangeNotifier {
  ProgressProvider(this._s) {
    _load();
  }

  final StorageService _s;

  int currentLevel = 1;
  int unlockedLevel = 1;
  final Set<int> completed = {};
  final Map<int, int> stars = {};
  final Map<int, int> bestMoves = {};
  bool musicOn = true;
  bool sfxOn = true;
  bool vibrationOn = true;
  Map<String, dynamic>? savedGame;

  void _load() {
    currentLevel = _s.getInt(StorageService.kCurrentLevel, 1);
    unlockedLevel = _s.getInt(StorageService.kUnlockedLevel, 1);
    musicOn = _s.getBool(StorageService.kMusic, true);
    sfxOn = _s.getBool(StorageService.kSfx, true);
    vibrationOn = _s.getBool(StorageService.kVibration, true);

    try {
      final c = _s.getString(StorageService.kCompleted);
      if (c != null) {
        completed.addAll((jsonDecode(c) as List).map((e) => e as int));
      }
      final st = _s.getString(StorageService.kStars);
      if (st != null) {
        (jsonDecode(st) as Map<String, dynamic>)
            .forEach((k, v) => stars[int.parse(k)] = v as int);
      }
      final b = _s.getString(StorageService.kBest);
      if (b != null) {
        (jsonDecode(b) as Map<String, dynamic>)
            .forEach((k, v) => bestMoves[int.parse(k)] = v as int);
      }
      final g = _s.getString(StorageService.kSavedGame);
      if (g != null) savedGame = jsonDecode(g) as Map<String, dynamic>;
    } catch (_) {
      // Corrupt data: fall back to defaults silently.
    }
    unlockedLevel = unlockedLevel.clamp(1, LevelManager.totalLevels).toInt();
    currentLevel = currentLevel.clamp(1, LevelManager.totalLevels).toInt();
  }

  // ---------- derived ----------
  int get totalStars => stars.values.fold(0, (a, b) => a + b);
  int get completedCount => completed.length;
  int get maxStars => LevelManager.totalLevels * 3;
  int get perfectLevels => stars.values.where((s) => s == 3).length;
  bool get hasProgress => completed.isNotEmpty || savedGame != null;
  bool isUnlocked(int level) => level <= unlockedLevel;
  bool isCompleted(int level) => completed.contains(level);
  int starsOf(int level) => stars[level] ?? 0;

  // ---------- progress ----------
  void setCurrentLevel(int level) {
    currentLevel = level;
    _s.setInt(StorageService.kCurrentLevel, level);
  }

  /// Returns true when [moves] is a new personal best for the level.
  bool recordCompletion(int level, int moves, int starsEarned) {
    final prev = bestMoves[level];
    final newBest = prev == null || moves < prev;
    if (newBest) bestMoves[level] = moves;
    stars[level] = math.max(stars[level] ?? 0, starsEarned);
    completed.add(level);
    if (level < LevelManager.totalLevels && unlockedLevel < level + 1) {
      unlockedLevel = level + 1;
    }
    currentLevel = math.min(level + 1, LevelManager.totalLevels);
    _persistProgress();
    notifyListeners();
    return newBest;
  }

  void _persistProgress() {
    _s.setInt(StorageService.kCurrentLevel, currentLevel);
    _s.setInt(StorageService.kUnlockedLevel, unlockedLevel);
    _s.setString(StorageService.kCompleted, jsonEncode(completed.toList()));
    _s.setString(StorageService.kStars,
        jsonEncode(stars.map((k, v) => MapEntry(k.toString(), v))));
    _s.setString(StorageService.kBest,
        jsonEncode(bestMoves.map((k, v) => MapEntry(k.toString(), v))));
  }

  // ---------- in-progress game ----------
  void saveGame(Map<String, dynamic> data) {
    savedGame = data;
    _s.setString(StorageService.kSavedGame, jsonEncode(data));
  }

  void clearSavedGame() {
    savedGame = null;
    _s.remove(StorageService.kSavedGame);
  }

  // ---------- settings ----------
  void setMusic(bool v) {
    musicOn = v;
    _s.setBool(StorageService.kMusic, v);
    notifyListeners();
  }

  void setSfx(bool v) {
    sfxOn = v;
    _s.setBool(StorageService.kSfx, v);
    notifyListeners();
  }

  void setVibration(bool v) {
    vibrationOn = v;
    _s.setBool(StorageService.kVibration, v);
    notifyListeners();
  }

  Future<void> resetProgress() async {
    currentLevel = 1;
    unlockedLevel = 1;
    completed.clear();
    stars.clear();
    bestMoves.clear();
    savedGame = null;
    await _s.remove(StorageService.kSavedGame);
    _persistProgress();
    notifyListeners();
  }
}
