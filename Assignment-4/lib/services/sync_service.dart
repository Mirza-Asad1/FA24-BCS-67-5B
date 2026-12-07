import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../data/local_db.dart';
import '../models/student.dart';

/// Offline-first sync: push local changes (upsert by UUID => idempotent, no duplicates),
/// then pull remote changes newer than the last pull timestamp.
class SyncService {
  SyncService(this._db, this._client);
  final LocalDb _db;
  final SupabaseClient _client;

  final ValueNotifier<bool> isOnline = ValueNotifier(true);
  final ValueNotifier<bool> isSyncing = ValueNotifier(false);
  VoidCallback? onChanged;

  bool _again = false;
  StreamSubscription? _sub;
  StreamSubscription<AuthState>? _authSub;
  Timer? _timer;

  bool _online(List<ConnectivityResult> r) =>
      !r.contains(ConnectivityResult.none);

  Future<void> start() async {
    await _db.resetStuckSyncing(); // recover from app kill mid-sync
    isOnline.value = _online(await Connectivity().checkConnectivity());
    _authSub = _client.auth.onAuthStateChange.listen((state) {
      onChanged?.call();
      if (state.event == AuthChangeEvent.signedIn) syncNow();
    });
    _sub = Connectivity().onConnectivityChanged.listen((r) {
      isOnline.value = _online(r);
      if (isOnline.value) syncNow(); // internet is back -> sync automatically
    });
    _timer = Timer.periodic(
        const Duration(seconds: 30), (_) => syncNow()); // retries failures
    syncNow();
  }

  void dispose() {
    _sub?.cancel();
    _authSub?.cancel();
    _timer?.cancel();
  }

  Future<void> syncNow() async {
    if (!isOnline.value || _client.auth.currentUser == null) return;
    if (isSyncing.value) {
      _again = true;
      return;
    }
    isSyncing.value = true;
    try {
      do {
        _again = false;
        await _push();
        await _pull();
      } while (_again);
    } catch (e) {
      debugPrint('Sync error: $e');
    } finally {
      isSyncing.value = false;
      onChanged?.call();
    }
  }

  Future<void> _push() async {
    for (final s in await _db.pendingRows()) {
      await _db.setSyncing(s.id);
      onChanged?.call();
      try {
        var current = s;
        if (s.isDeleted && s.photoStoragePath != null) {
          current = s.copyWith(
            clearPhotoBytes: true,
            clearPhotoMimeType: true,
            clearPhotoStoragePath: true,
            photoNeedsUpload: false,
            photoDeletePath: s.photoStoragePath,
          );
        } else if (s.photoNeedsUpload && s.photoBytes != null) {
          final path = 'students/${s.id}/avatar';
          final mimeType = s.photoMimeType ?? 'image/jpeg';
          await _client.storage.from(AppConfig.studentPhotoBucket).uploadBinary(
                path,
                s.photoBytes!,
                fileOptions: FileOptions(
                  contentType: mimeType,
                  upsert: true,
                ),
              );
          await _db.markPhotoUploaded(s.id, s.updatedAt, path, mimeType);
          current = s.copyWith(
            photoStoragePath: path,
            photoMimeType: mimeType,
            photoNeedsUpload: false,
          );
        }

        await _client.from('students').upsert(current.toRemote());
        final pathsToRemove = <String>{
          if (current.photoDeletePath != null) current.photoDeletePath!,
        };
        for (final path in pathsToRemove) {
          await _client.storage
              .from(AppConfig.studentPhotoBucket)
              .remove([path]);
        }
        if (pathsToRemove.isNotEmpty) {
          await _db.clearPhotoDeletePath(s.id);
        }
        await _db.markSynced(current);
      } catch (e) {
        await _db.markFailed(s.id, e.toString());
      }
      onChanged?.call();
    }
  }

  Future<void> _pull() async {
    var since = await _db.getLastPull();
    const page = 500;
    while (true) {
      final rows = await _client
          .from('students')
          .select()
          .gt('updated_at', since)
          .order('updated_at')
          .limit(page);
      for (final r in rows) {
        var s = Student.fromRemote(r);
        if (!s.isDeleted && s.photoStoragePath != null) {
          final photoBytes = await _client.storage
              .from(AppConfig.studentPhotoBucket)
              .download(s.photoStoragePath!);
          s = s.copyWith(photoBytes: photoBytes, photoNeedsUpload: false);
        }
        await _db.applyRemote(s);
        if (s.updatedAt > since) since = s.updatedAt;
      }
      await _db.setLastPull(since);
      if (rows.length < page) break;
    }
  }
}
