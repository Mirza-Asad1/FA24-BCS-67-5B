import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper around SharedPreferences (local, offline persistence).
class StorageService {
  StorageService._(this._p);
  final SharedPreferences _p;

  static Future<StorageService> create() async =>
      StorageService._(await SharedPreferences.getInstance());

  static const kCurrentLevel = 'current_level';
  static const kUnlockedLevel = 'unlocked_level';
  static const kCompleted = 'completed_levels';
  static const kStars = 'level_stars';
  static const kBest = 'best_moves';
  static const kMusic = 'music_on';
  static const kSfx = 'sfx_on';
  static const kVibration = 'vibration_on';
  static const kSavedGame = 'saved_game';

  int getInt(String k, int def) => _p.getInt(k) ?? def;
  bool getBool(String k, bool def) => _p.getBool(k) ?? def;
  String? getString(String k) => _p.getString(k);

  Future<void> setInt(String k, int v) => _p.setInt(k, v);
  Future<void> setBool(String k, bool v) => _p.setBool(k, v);
  Future<void> setString(String k, String v) => _p.setString(k, v);
  Future<void> remove(String k) => _p.remove(k);
  Future<void> clearAll() => _p.clear();
}
