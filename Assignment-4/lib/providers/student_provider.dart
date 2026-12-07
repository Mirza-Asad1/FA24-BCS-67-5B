import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../data/local_db.dart';
import '../models/student.dart';
import '../services/sync_service.dart';

class StudentProvider extends ChangeNotifier {
  StudentProvider(this._db, this.sync);
  final LocalDb _db;
  final SyncService sync;

  List<Student> _all = [];
  String _query = '';
  String? _dept;

  String? get dept => _dept;
  int get total => _all.length;
  int count(SyncStatus s) => _all.where((e) => e.syncStatus == s).length;

  List<Student> get students {
    final q = _query.toLowerCase();
    return _all.where((s) {
      if (_dept != null && s.department != _dept) return false;
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          s.rollNo.toLowerCase().contains(q) ||
          s.regNo.toLowerCase().contains(q) ||
          s.phone.contains(q) ||
          s.department.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> init() async {
    sync.onChanged = load;
    await load();
    await sync.start();
  }

  Future<void> load() async {
    _all = await _db.getAll();
    notifyListeners();
  }

  void setQuery(String q) {
    _query = q;
    notifyListeners();
  }

  void setDept(String? d) {
    _dept = d;
    notifyListeners();
  }

  /// Returns an error message, or null on success.
  Future<String?> save({
    Student? existing,
    required String name,
    required String rollNo,
    required String regNo,
    required String phone,
    required String email,
    required String department,
    required int semester,
    required String address,
    String? gender,
    Uint8List? photoBytes,
    String? photoMimeType,
    bool removePhoto = false,
  }) async {
    if (await _db.exists('roll_no', rollNo, excludeId: existing?.id)) {
      return 'A student with this roll number already exists.';
    }
    if (await _db.exists('reg_no', regNo, excludeId: existing?.id)) {
      return 'A student with this registration number already exists.';
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final base = existing ??
        Student(
            id: const Uuid().v4(),
            name: name,
            rollNo: rollNo,
            regNo: regNo,
            phone: phone,
            department: department,
            semester: semester,
            createdAt: now,
            updatedAt: now);
    var updated = base;
    if (removePhoto) {
      updated = base.copyWith(
        clearPhotoBytes: true,
        clearPhotoMimeType: true,
        clearPhotoStoragePath: true,
        photoNeedsUpload: false,
        photoDeletePath: base.photoStoragePath ?? base.photoDeletePath,
      );
    } else if (photoBytes != null) {
      updated = base.copyWith(
        photoBytes: photoBytes,
        photoMimeType: photoMimeType,
        clearPhotoStoragePath: true,
        photoNeedsUpload: true,
        clearPhotoDeletePath: true,
      );
    }
    await _db.save(updated.copyWith(
      name: name,
      rollNo: rollNo,
      regNo: regNo,
      phone: phone,
      email: email,
      department: department,
      semester: semester,
      address: address,
      gender: gender,
      updatedAt: now,
      syncStatus: SyncStatus.pending,
      isDeleted: false,
    ));
    await load();
    sync.syncNow();
    return null;
  }

  Future<void> delete(String id) async {
    await _db.softDelete(id);
    await load();
    sync.syncNow();
  }

  Future<void> retry() => sync.syncNow();
}
