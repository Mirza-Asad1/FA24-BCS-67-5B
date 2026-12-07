import 'dart:typed_data';

enum SyncStatus { pending, syncing, synced, failed }

class Student {
  final String id, name, rollNo, regNo, phone, email, department, address;
  final int semester, createdAt, updatedAt;
  final SyncStatus syncStatus;
  final bool isDeleted;
  final String? lastError;
  final String? gender, photoMimeType, photoStoragePath, photoDeletePath;
  final Uint8List? photoBytes;
  final bool photoNeedsUpload;

  const Student({
    required this.id,
    required this.name,
    required this.rollNo,
    required this.regNo,
    required this.phone,
    this.email = '',
    required this.department,
    required this.semester,
    this.address = '',
    required this.createdAt,
    required this.updatedAt,
    this.syncStatus = SyncStatus.pending,
    this.isDeleted = false,
    this.lastError,
    this.gender,
    this.photoBytes,
    this.photoMimeType,
    this.photoStoragePath,
    this.photoNeedsUpload = false,
    this.photoDeletePath,
  });

  Student copyWith({
    String? name,
    String? rollNo,
    String? regNo,
    String? phone,
    String? email,
    String? department,
    String? address,
    int? semester,
    int? updatedAt,
    SyncStatus? syncStatus,
    bool? isDeleted,
    String? gender,
    Uint8List? photoBytes,
    bool clearPhotoBytes = false,
    String? photoMimeType,
    bool clearPhotoMimeType = false,
    String? photoStoragePath,
    bool clearPhotoStoragePath = false,
    bool? photoNeedsUpload,
    String? photoDeletePath,
    bool clearPhotoDeletePath = false,
  }) =>
      Student(
        id: id,
        createdAt: createdAt,
        name: name ?? this.name,
        rollNo: rollNo ?? this.rollNo,
        regNo: regNo ?? this.regNo,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        department: department ?? this.department,
        address: address ?? this.address,
        semester: semester ?? this.semester,
        updatedAt: updatedAt ?? this.updatedAt,
        syncStatus: syncStatus ?? this.syncStatus,
        isDeleted: isDeleted ?? this.isDeleted,
        gender: gender ?? this.gender,
        photoBytes: clearPhotoBytes ? null : photoBytes ?? this.photoBytes,
        photoMimeType:
            clearPhotoMimeType ? null : photoMimeType ?? this.photoMimeType,
        photoStoragePath: clearPhotoStoragePath
            ? null
            : photoStoragePath ?? this.photoStoragePath,
        photoNeedsUpload: photoNeedsUpload ?? this.photoNeedsUpload,
        photoDeletePath: clearPhotoDeletePath
            ? null
            : photoDeletePath ?? this.photoDeletePath,
      );

  Map<String, Object?> toLocal() => {
        'id': id,
        'name': name,
        'roll_no': rollNo,
        'reg_no': regNo,
        'phone': phone,
        'email': email,
        'department': department,
        'semester': semester,
        'address': address,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'sync_status': syncStatus.name,
        'is_deleted': isDeleted ? 1 : 0,
        'last_error': lastError,
        'gender': gender,
        'photo_bytes': photoBytes,
        'photo_mime_type': photoMimeType,
        'photo_path': photoStoragePath,
        'photo_needs_upload': photoNeedsUpload ? 1 : 0,
        'photo_delete_path': photoDeletePath,
      };

  factory Student.fromLocal(Map<String, Object?> m) => Student(
        id: m['id'] as String,
        name: m['name'] as String,
        rollNo: m['roll_no'] as String,
        regNo: m['reg_no'] as String,
        phone: m['phone'] as String,
        email: (m['email'] as String?) ?? '',
        department: m['department'] as String,
        semester: m['semester'] as int,
        address: (m['address'] as String?) ?? '',
        createdAt: m['created_at'] as int,
        updatedAt: m['updated_at'] as int,
        syncStatus: SyncStatus.values.byName(m['sync_status'] as String),
        isDeleted: (m['is_deleted'] as int) == 1,
        lastError: m['last_error'] as String?,
        gender: m['gender'] as String?,
        photoBytes: m['photo_bytes'] as Uint8List?,
        photoMimeType: m['photo_mime_type'] as String?,
        photoStoragePath: m['photo_path'] as String?,
        photoNeedsUpload: (m['photo_needs_upload'] as int? ?? 0) == 1,
        photoDeletePath: m['photo_delete_path'] as String?,
      );

  Map<String, dynamic> toRemote() => {
        'id': id,
        'name': name,
        'roll_no': rollNo,
        'reg_no': regNo,
        'phone': phone,
        'email': email,
        'department': department,
        'semester': semester,
        'address': address,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'is_deleted': isDeleted,
        'gender': gender,
        'photo_path': photoStoragePath,
        'photo_mime_type': photoMimeType,
      };

  factory Student.fromRemote(Map<String, dynamic> m) => Student(
        id: m['id'] as String,
        name: m['name'] as String,
        rollNo: m['roll_no'] as String,
        regNo: m['reg_no'] as String,
        phone: m['phone'] as String,
        email: (m['email'] as String?) ?? '',
        department: m['department'] as String,
        semester: (m['semester'] as num).toInt(),
        address: (m['address'] as String?) ?? '',
        createdAt: (m['created_at'] as num).toInt(),
        updatedAt: (m['updated_at'] as num).toInt(),
        syncStatus: SyncStatus.synced,
        isDeleted: m['is_deleted'] as bool? ?? false,
        gender: m['gender'] as String?,
        photoMimeType: m['photo_mime_type'] as String?,
        photoStoragePath: m['photo_path'] as String?,
      );
}
