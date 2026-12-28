import 'package:flutter/foundation.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/service_categories.dart';
import '../enums/domain_enums.dart';

@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.role,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.emailVerified,
    required this.phoneVerified,
    required this.accountStatus,
    required this.city,
    required this.address,
    required this.initials,
    required this.createdAt,
    required this.updatedAt,
    this.warningCount = 0,
    this.photoTag,
  });

  final String id;
  final UserRole role;
  final String fullName;
  final String email;
  final String phone;
  final bool emailVerified;
  final bool phoneVerified;
  final AccountStatus accountStatus;
  final String city;
  final String address;
  final String initials;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int warningCount;
  final String? photoTag;

  /// Phone numbers are not confirmed by SMS, so only the email counts.
  bool get isFullyVerified => emailVerified;

  AppUser copyWith({
    String? fullName,
    String? phone,
    bool? emailVerified,
    bool? phoneVerified,
    AccountStatus? accountStatus,
    String? city,
    String? address,
    String? initials,
    DateTime? updatedAt,
    int? warningCount,
    String? photoTag,
  }) {
    return AppUser(
      id: id,
      role: role,
      fullName: fullName ?? this.fullName,
      email: email,
      phone: phone ?? this.phone,
      emailVerified: emailVerified ?? this.emailVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      accountStatus: accountStatus ?? this.accountStatus,
      city: city ?? this.city,
      address: address ?? this.address,
      initials: initials ?? this.initials,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      warningCount: warningCount ?? this.warningCount,
      photoTag: photoTag ?? this.photoTag,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'emailVerified': emailVerified,
        'phoneVerified': phoneVerified,
        'accountStatus': accountStatus.name,
        'city': city,
        'address': address,
        'initials': initials,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'warningCount': warningCount,
        'photoTag': photoTag,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        role: UserRole.values.byName(json['role'] as String),
        fullName: json['fullName'] as String,
        email: json['email'] as String,
        phone: json['phone'] as String,
        emailVerified: json['emailVerified'] as bool? ?? false,
        phoneVerified: json['phoneVerified'] as bool? ?? false,
        accountStatus:
            AccountStatus.values.byName(json['accountStatus'] as String),
        city: json['city'] as String,
        address: json['address'] as String,
        initials: json['initials'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        warningCount: json['warningCount'] as int? ?? 0,
        photoTag: json['photoTag'] as String?,
      );
}

@immutable
class ServiceAddressEntity {
  const ServiceAddressEntity({
    required this.id,
    required this.ownerId,
    required this.label,
    required this.area,
    required this.city,
    required this.formattedAddress,
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  final String id;
  final String ownerId;
  final String label;
  final String area;
  final String city;
  final String formattedAddress;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  String get shortLocation => '$area, $city';

  ServiceAddressEntity copyWith({
    String? label,
    String? area,
    String? city,
    String? formattedAddress,
    double? latitude,
    double? longitude,
    bool? isDefault,
  }) {
    return ServiceAddressEntity(
      id: id,
      ownerId: ownerId,
      label: label ?? this.label,
      area: area ?? this.area,
      city: city ?? this.city,
      formattedAddress: formattedAddress ?? this.formattedAddress,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerId': ownerId,
        'label': label,
        'area': area,
        'city': city,
        'formattedAddress': formattedAddress,
        'latitude': latitude,
        'longitude': longitude,
        'isDefault': isDefault,
      };

  factory ServiceAddressEntity.fromJson(Map<String, dynamic> json) =>
      ServiceAddressEntity(
        id: json['id'] as String,
        ownerId: json['ownerId'] as String,
        label: json['label'] as String,
        area: json['area'] as String,
        city: json['city'] as String,
        formattedAddress: json['formattedAddress'] as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        isDefault: json['isDefault'] as bool? ?? false,
      );
}

@immutable
class ServiceCategoryEntity {
  const ServiceCategoryEntity({
    required this.id,
    required this.name,
    required this.description,
    this.active = true,
  });

  final ServiceCategoryId id;
  final String name;
  final String description;
  final bool active;

  ServiceCategoryEntity copyWith({String? description, bool? active}) {
    return ServiceCategoryEntity(
      id: id,
      name: name,
      description: description ?? this.description,
      active: active ?? this.active,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id.name,
        'name': name,
        'description': description,
        'active': active,
      };

  factory ServiceCategoryEntity.fromJson(Map<String, dynamic> json) =>
      ServiceCategoryEntity(
        id: ServiceCategoryId.values.byName(json['id'] as String),
        name: json['name'] as String,
        description: json['description'] as String,
        active: json['active'] as bool? ?? true,
      );
}

@immutable
class DailyScheduleRule {
  const DailyScheduleRule({
    required this.weekday, // DateTime.monday (1) .. DateTime.sunday (7)
    required this.enabled,
    required this.startMinutes, // minutes since midnight
    required this.endMinutes,
  });

  final int weekday;
  final bool enabled;
  final int startMinutes;
  final int endMinutes;

  String get dayShortName => switch (weekday) {
        1 => 'Mon',
        2 => 'Tue',
        3 => 'Wed',
        4 => 'Thu',
        5 => 'Fri',
        6 => 'Sat',
        _ => 'Sun',
      };

  String get formattedWindow =>
      enabled ? '${_fmtMin(startMinutes)} – ${_fmtMin(endMinutes)}' : 'Not Available';

  static String _fmtMin(int totalMinutes) {
    final h24 = (totalMinutes ~/ 60) % 24;
    final m = totalMinutes % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  DailyScheduleRule copyWith({
    bool? enabled,
    int? startMinutes,
    int? endMinutes,
  }) {
    return DailyScheduleRule(
      weekday: weekday,
      enabled: enabled ?? this.enabled,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
        'weekday': weekday,
        'enabled': enabled,
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
      };

  factory DailyScheduleRule.fromJson(Map<String, dynamic> json) =>
      DailyScheduleRule(
        weekday: json['weekday'] as int,
        enabled: json['enabled'] as bool,
        startMinutes: json['startMinutes'] as int,
        endMinutes: json['endMinutes'] as int,
      );
}

@immutable
class AvailabilityRules {
  const AvailabilityRules({
    required this.providerId,
    required this.weeklySchedule,
    this.unavailableDatesIso = const [],
    this.bufferMinutes = 30,
    this.minimumGapMinutes = 30,
    this.travelTimeMinutes = 25,
  });

  final String providerId;
  final List<DailyScheduleRule> weeklySchedule;
  final List<String> unavailableDatesIso; // yyyy-MM-dd
  final int bufferMinutes;
  final int minimumGapMinutes;
  final int travelTimeMinutes;

  AvailabilityRules copyWith({
    List<DailyScheduleRule>? weeklySchedule,
    List<String>? unavailableDatesIso,
    int? bufferMinutes,
    int? minimumGapMinutes,
    int? travelTimeMinutes,
  }) {
    return AvailabilityRules(
      providerId: providerId,
      weeklySchedule: weeklySchedule ?? this.weeklySchedule,
      unavailableDatesIso: unavailableDatesIso ?? this.unavailableDatesIso,
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      minimumGapMinutes: minimumGapMinutes ?? this.minimumGapMinutes,
      travelTimeMinutes: travelTimeMinutes ?? this.travelTimeMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'weeklySchedule': weeklySchedule.map((d) => d.toJson()).toList(),
        'unavailableDatesIso': unavailableDatesIso,
        'bufferMinutes': bufferMinutes,
        'minimumGapMinutes': minimumGapMinutes,
        'travelTimeMinutes': travelTimeMinutes,
      };

  factory AvailabilityRules.fromJson(Map<String, dynamic> json) =>
      AvailabilityRules(
        providerId: json['providerId'] as String,
        weeklySchedule: (json['weeklySchedule'] as List)
            .map((e) => DailyScheduleRule.fromJson(e as Map<String, dynamic>))
            .toList(),
        unavailableDatesIso:
            List<String>.from(json['unavailableDatesIso'] as List? ?? const []),
        bufferMinutes: json['bufferMinutes'] as int? ?? 30,
        minimumGapMinutes: json['minimumGapMinutes'] as int? ?? 30,
        travelTimeMinutes: json['travelTimeMinutes'] as int? ?? 25,
      );
}

@immutable
class ProviderProfile {
  const ProviderProfile({
    required this.userId,
    required this.displayName,
    required this.categoryId,
    required this.skills,
    required this.experienceYears,
    required this.description,
    required this.startingChargePkr,
    required this.visitFeePkr,
    required this.additionalWorkNote,
    required this.city,
    required this.primaryArea,
    required this.serviceAreas,
    required this.serviceRadiusKm,
    required this.travelChargePerKmPkr,
    required this.ratingAggregate,
    required this.reviewCount,
    required this.completedJobsCount,
    required this.distanceKm,
    required this.isOnline,
    required this.maxAdvanceBookingDays,
    required this.avgServiceDurationMinutes,
    required this.initials,
    required this.avatarStartHex,
    required this.avatarEndHex,
  });

  final String userId;
  final String displayName;
  final ServiceCategoryId categoryId;
  final List<String> skills;
  final int experienceYears;
  final String description;
  final int startingChargePkr;
  final int visitFeePkr;
  final String additionalWorkNote;
  final String city;
  final String primaryArea;
  final List<String> serviceAreas;
  final double serviceRadiusKm;
  final int travelChargePerKmPkr;
  final double ratingAggregate;
  final int reviewCount;
  final int completedJobsCount;
  final double distanceKm;
  final bool isOnline;
  final int maxAdvanceBookingDays;
  final int avgServiceDurationMinutes;
  final String initials;
  final int avatarStartHex;
  final int avatarEndHex;

  ProviderProfile copyWith({
    String? displayName,
    ServiceCategoryId? categoryId,
    List<String>? skills,
    int? experienceYears,
    String? description,
    int? startingChargePkr,
    int? visitFeePkr,
    String? additionalWorkNote,
    String? city,
    String? primaryArea,
    List<String>? serviceAreas,
    double? serviceRadiusKm,
    int? travelChargePerKmPkr,
    double? ratingAggregate,
    int? reviewCount,
    int? completedJobsCount,
    bool? isOnline,
    int? maxAdvanceBookingDays,
    int? avgServiceDurationMinutes,
  }) {
    return ProviderProfile(
      userId: userId,
      displayName: displayName ?? this.displayName,
      categoryId: categoryId ?? this.categoryId,
      skills: skills ?? this.skills,
      experienceYears: experienceYears ?? this.experienceYears,
      description: description ?? this.description,
      startingChargePkr: startingChargePkr ?? this.startingChargePkr,
      visitFeePkr: visitFeePkr ?? this.visitFeePkr,
      additionalWorkNote: additionalWorkNote ?? this.additionalWorkNote,
      city: city ?? this.city,
      primaryArea: primaryArea ?? this.primaryArea,
      serviceAreas: serviceAreas ?? this.serviceAreas,
      serviceRadiusKm: serviceRadiusKm ?? this.serviceRadiusKm,
      travelChargePerKmPkr: travelChargePerKmPkr ?? this.travelChargePerKmPkr,
      ratingAggregate: ratingAggregate ?? this.ratingAggregate,
      reviewCount: reviewCount ?? this.reviewCount,
      completedJobsCount: completedJobsCount ?? this.completedJobsCount,
      distanceKm: distanceKm,
      isOnline: isOnline ?? this.isOnline,
      maxAdvanceBookingDays:
          maxAdvanceBookingDays ?? this.maxAdvanceBookingDays,
      avgServiceDurationMinutes:
          avgServiceDurationMinutes ?? this.avgServiceDurationMinutes,
      initials: initials,
      avatarStartHex: avatarStartHex,
      avatarEndHex: avatarEndHex,
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'displayName': displayName,
        'categoryId': categoryId.name,
        'skills': skills,
        'experienceYears': experienceYears,
        'description': description,
        'startingChargePkr': startingChargePkr,
        'visitFeePkr': visitFeePkr,
        'additionalWorkNote': additionalWorkNote,
        'city': city,
        'primaryArea': primaryArea,
        'serviceAreas': serviceAreas,
        'serviceRadiusKm': serviceRadiusKm,
        'travelChargePerKmPkr': travelChargePerKmPkr,
        'ratingAggregate': ratingAggregate,
        'reviewCount': reviewCount,
        'completedJobsCount': completedJobsCount,
        'distanceKm': distanceKm,
        'isOnline': isOnline,
        'maxAdvanceBookingDays': maxAdvanceBookingDays,
        'avgServiceDurationMinutes': avgServiceDurationMinutes,
        'initials': initials,
        'avatarStartHex': avatarStartHex,
        'avatarEndHex': avatarEndHex,
      };

  factory ProviderProfile.fromJson(Map<String, dynamic> json) =>
      ProviderProfile(
        userId: json['userId'] as String,
        displayName: json['displayName'] as String,
        categoryId:
            ServiceCategoryId.values.byName(json['categoryId'] as String),
        skills: List<String>.from(json['skills'] as List),
        experienceYears: json['experienceYears'] as int,
        description: json['description'] as String,
        startingChargePkr: json['startingChargePkr'] as int,
        visitFeePkr: json['visitFeePkr'] as int,
        additionalWorkNote: json['additionalWorkNote'] as String? ?? '',
        city: json['city'] as String,
        primaryArea: json['primaryArea'] as String,
        serviceAreas: List<String>.from(json['serviceAreas'] as List),
        serviceRadiusKm: (json['serviceRadiusKm'] as num).toDouble(),
        travelChargePerKmPkr: json['travelChargePerKmPkr'] as int? ?? 0,
        ratingAggregate: (json['ratingAggregate'] as num).toDouble(),
        reviewCount: json['reviewCount'] as int,
        completedJobsCount: json['completedJobsCount'] as int,
        distanceKm: (json['distanceKm'] as num).toDouble(),
        isOnline: json['isOnline'] as bool? ?? true,
        maxAdvanceBookingDays: json['maxAdvanceBookingDays'] as int? ?? 14,
        avgServiceDurationMinutes:
            json['avgServiceDurationMinutes'] as int? ?? 90,
        initials: json['initials'] as String,
        avatarStartHex: json['avatarStartHex'] as int,
        avatarEndHex: json['avatarEndHex'] as int,
      );
}

@immutable
class PortfolioItem {
  const PortfolioItem({
    required this.id,
    required this.providerId,
    required this.title,
    required this.caption,
    required this.themeKey,
    required this.moderationStatus,
    required this.createdAt,
  });

  final String id;
  final String providerId;
  final String title;
  final String caption;
  final String themeKey; // electrical | plumbing | ac | carpentry
  final ModerationStatus moderationStatus;
  final DateTime createdAt;

  PortfolioItem copyWith({ModerationStatus? moderationStatus}) => PortfolioItem(
        id: id,
        providerId: providerId,
        title: title,
        caption: caption,
        themeKey: themeKey,
        moderationStatus: moderationStatus ?? this.moderationStatus,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'providerId': providerId,
        'title': title,
        'caption': caption,
        'themeKey': themeKey,
        'moderationStatus': moderationStatus.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PortfolioItem.fromJson(Map<String, dynamic> json) => PortfolioItem(
        id: json['id'] as String,
        providerId: json['providerId'] as String,
        title: json['title'] as String,
        caption: json['caption'] as String,
        themeKey: json['themeKey'] as String,
        moderationStatus:
            ModerationStatus.values.byName(json['moderationStatus'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

@immutable
class DiscountOffer {
  const DiscountOffer({
    required this.id,
    required this.providerId,
    required this.categoryId,
    required this.title,
    required this.type,
    required this.value,
    required this.startAt,
    required this.endAt,
    required this.active,
    required this.reviewStatus,
  });

  final String id;
  final String providerId;
  final ServiceCategoryId categoryId;
  final String title;
  final DiscountType type;
  final int value; // percent (1..80) or fixed PKR
  final DateTime startAt;
  final DateTime endAt;
  final bool active;
  final ModerationStatus reviewStatus;

  DiscountOffer copyWith({bool? active, ModerationStatus? reviewStatus}) =>
      DiscountOffer(
        id: id,
        providerId: providerId,
        categoryId: categoryId,
        title: title,
        type: type,
        value: value,
        startAt: startAt,
        endAt: endAt,
        active: active ?? this.active,
        reviewStatus: reviewStatus ?? this.reviewStatus,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'providerId': providerId,
        'categoryId': categoryId.name,
        'title': title,
        'type': type.name,
        'value': value,
        'startAt': startAt.toIso8601String(),
        'endAt': endAt.toIso8601String(),
        'active': active,
        'reviewStatus': reviewStatus.name,
      };

  factory DiscountOffer.fromJson(Map<String, dynamic> json) => DiscountOffer(
        id: json['id'] as String,
        providerId: json['providerId'] as String,
        categoryId:
            ServiceCategoryId.values.byName(json['categoryId'] as String),
        title: json['title'] as String,
        type: DiscountType.values.byName(json['type'] as String),
        value: json['value'] as int,
        startAt: DateTime.parse(json['startAt'] as String),
        endAt: DateTime.parse(json['endAt'] as String),
        active: json['active'] as bool,
        reviewStatus:
            ModerationStatus.values.byName(json['reviewStatus'] as String),
      );
}

@immutable
class PriceProposal {
  const PriceProposal({
    required this.id,
    required this.bookingId,
    required this.providerId,
    required this.serviceVisitPkr,
    required this.laborWorkPkr,
    this.travelChargePkr = 0,
    this.discountAmountPkr = 0,
    this.note = '',
    required this.status,
    required this.proposedAt,
    this.respondedAt,
  });

  final String id;
  final String bookingId;
  final String providerId;
  final int serviceVisitPkr;
  final int laborWorkPkr;
  final int travelChargePkr;
  final int discountAmountPkr;
  final String note;
  final ProposalStatus status;
  final DateTime proposedAt;
  final DateTime? respondedAt;

  int get totalPkr =>
      (serviceVisitPkr + laborWorkPkr + travelChargePkr - discountAmountPkr)
          .clamp(0, 10000000);

  PriceProposal copyWith({ProposalStatus? status, DateTime? respondedAt}) =>
      PriceProposal(
        id: id,
        bookingId: bookingId,
        providerId: providerId,
        serviceVisitPkr: serviceVisitPkr,
        laborWorkPkr: laborWorkPkr,
        travelChargePkr: travelChargePkr,
        discountAmountPkr: discountAmountPkr,
        note: note,
        status: status ?? this.status,
        proposedAt: proposedAt,
        respondedAt: respondedAt ?? this.respondedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'providerId': providerId,
        'serviceVisitPkr': serviceVisitPkr,
        'laborWorkPkr': laborWorkPkr,
        'travelChargePkr': travelChargePkr,
        'discountAmountPkr': discountAmountPkr,
        'note': note,
        'status': status.name,
        'proposedAt': proposedAt.toIso8601String(),
        'respondedAt': respondedAt?.toIso8601String(),
      };

  factory PriceProposal.fromJson(Map<String, dynamic> json) => PriceProposal(
        id: json['id'] as String,
        bookingId: json['bookingId'] as String,
        providerId: json['providerId'] as String,
        serviceVisitPkr: json['serviceVisitPkr'] as int,
        laborWorkPkr: json['laborWorkPkr'] as int,
        travelChargePkr: json['travelChargePkr'] as int? ?? 0,
        discountAmountPkr: json['discountAmountPkr'] as int? ?? 0,
        note: json['note'] as String? ?? '',
        status: ProposalStatus.values.byName(json['status'] as String),
        proposedAt: DateTime.parse(json['proposedAt'] as String),
        respondedAt: json['respondedAt'] != null
            ? DateTime.parse(json['respondedAt'] as String)
            : null,
      );
}

@immutable
class RescheduleRequest {
  const RescheduleRequest({
    required this.id,
    required this.proposedById,
    required this.proposedByRole,
    required this.proposedStart,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.respondedAt,
  });

  final String id;
  final String proposedById;
  final UserRole proposedByRole;
  final DateTime proposedStart;
  final String reason;
  final RescheduleStatus status;
  final DateTime createdAt;
  final DateTime? respondedAt;

  RescheduleRequest copyWith({
    RescheduleStatus? status,
    DateTime? respondedAt,
  }) =>
      RescheduleRequest(
        id: id,
        proposedById: proposedById,
        proposedByRole: proposedByRole,
        proposedStart: proposedStart,
        reason: reason,
        status: status ?? this.status,
        createdAt: createdAt,
        respondedAt: respondedAt ?? this.respondedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'proposedById': proposedById,
        'proposedByRole': proposedByRole.name,
        'proposedStart': proposedStart.toIso8601String(),
        'reason': reason,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'respondedAt': respondedAt?.toIso8601String(),
      };

  factory RescheduleRequest.fromJson(Map<String, dynamic> json) =>
      RescheduleRequest(
        id: json['id'] as String,
        proposedById: json['proposedById'] as String,
        proposedByRole:
            UserRole.values.byName(json['proposedByRole'] as String),
        proposedStart: DateTime.parse(json['proposedStart'] as String),
        reason: json['reason'] as String,
        status: RescheduleStatus.values.byName(json['status'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        respondedAt: json['respondedAt'] != null
            ? DateTime.parse(json['respondedAt'] as String)
            : null,
      );
}

@immutable
class BookingEvent {
  const BookingEvent({
    required this.id,
    required this.bookingId,
    required this.actorId,
    required this.actorName,
    required this.eventType,
    required this.summary,
    this.reason,
    this.oldValue,
    this.newValue,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String actorId;
  final String actorName;
  final BookingEventType eventType;
  final String summary;
  final String? reason;
  final String? oldValue;
  final String? newValue;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'actorId': actorId,
        'actorName': actorName,
        'eventType': eventType.name,
        'summary': summary,
        'reason': reason,
        'oldValue': oldValue,
        'newValue': newValue,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BookingEvent.fromJson(Map<String, dynamic> json) => BookingEvent(
        id: json['id'] as String,
        bookingId: json['bookingId'] as String,
        actorId: json['actorId'] as String,
        actorName: json['actorName'] as String,
        eventType:
            BookingEventType.values.byName(json['eventType'] as String),
        summary: json['summary'] as String,
        reason: json['reason'] as String?,
        oldValue: json['oldValue'] as String?,
        newValue: json['newValue'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

@immutable
class Booking {
  const Booking({
    required this.id,
    required this.bookingCode,
    required this.customerId,
    required this.customerName,
    required this.providerId,
    required this.providerName,
    required this.categoryId,
    required this.description,
    this.photoNotes = const [],
    this.notes = '',
    this.specialInstructions = '',
    required this.addressSnapshot,
    required this.areaLabel,
    required this.preferredStart,
    required this.durationEstimateMinutes,
    required this.estimatedTravelChargePkr,
    required this.urgent,
    required this.status,
    required this.expiresAt,
    required this.checkInStatus,
    this.providerArrivedAt,
    this.customerConfirmedArrivalAt,
    this.arrivalDisputeReason,
    this.startedAt,
    this.completedAt,
    this.cancelledById,
    this.cancellationReason,
    this.acceptedPricePkr,
    this.rescheduleRequest,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String bookingCode;
  final String customerId;
  final String customerName;
  final String providerId;
  final String providerName;
  final ServiceCategoryId categoryId;
  final String description;
  final List<String> photoNotes;
  final String notes;
  final String specialInstructions;
  final String addressSnapshot;
  final String areaLabel;
  final DateTime preferredStart;
  final int durationEstimateMinutes;
  final int estimatedTravelChargePkr;
  final bool urgent;
  final BookingStatus status;
  final DateTime expiresAt;
  final CheckInStatus checkInStatus;
  final DateTime? providerArrivedAt;
  final DateTime? customerConfirmedArrivalAt;
  final String? arrivalDisputeReason;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? cancelledById;
  final String? cancellationReason;
  final int? acceptedPricePkr;
  final RescheduleRequest? rescheduleRequest;
  final DateTime createdAt;
  final DateTime updatedAt;

  Booking copyWith({
    DateTime? preferredStart,
    BookingStatus? status,
    CheckInStatus? checkInStatus,
    DateTime? providerArrivedAt,
    DateTime? customerConfirmedArrivalAt,
    String? arrivalDisputeReason,
    DateTime? startedAt,
    DateTime? completedAt,
    String? cancelledById,
    String? cancellationReason,
    int? acceptedPricePkr,
    RescheduleRequest? rescheduleRequest,
    bool clearReschedule = false,
    DateTime? updatedAt,
  }) {
    return Booking(
      id: id,
      bookingCode: bookingCode,
      customerId: customerId,
      customerName: customerName,
      providerId: providerId,
      providerName: providerName,
      categoryId: categoryId,
      description: description,
      photoNotes: photoNotes,
      notes: notes,
      specialInstructions: specialInstructions,
      addressSnapshot: addressSnapshot,
      areaLabel: areaLabel,
      preferredStart: preferredStart ?? this.preferredStart,
      durationEstimateMinutes: durationEstimateMinutes,
      estimatedTravelChargePkr: estimatedTravelChargePkr,
      urgent: urgent,
      status: status ?? this.status,
      expiresAt: expiresAt,
      checkInStatus: checkInStatus ?? this.checkInStatus,
      providerArrivedAt: providerArrivedAt ?? this.providerArrivedAt,
      customerConfirmedArrivalAt:
          customerConfirmedArrivalAt ?? this.customerConfirmedArrivalAt,
      arrivalDisputeReason: arrivalDisputeReason ?? this.arrivalDisputeReason,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      cancelledById: cancelledById ?? this.cancelledById,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      acceptedPricePkr: acceptedPricePkr ?? this.acceptedPricePkr,
      rescheduleRequest: clearReschedule
          ? null
          : (rescheduleRequest ?? this.rescheduleRequest),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingCode': bookingCode,
        'customerId': customerId,
        'customerName': customerName,
        'providerId': providerId,
        'providerName': providerName,
        'categoryId': categoryId.name,
        'description': description,
        'photoNotes': photoNotes,
        'notes': notes,
        'specialInstructions': specialInstructions,
        'addressSnapshot': addressSnapshot,
        'areaLabel': areaLabel,
        'preferredStart': preferredStart.toIso8601String(),
        'durationEstimateMinutes': durationEstimateMinutes,
        'estimatedTravelChargePkr': estimatedTravelChargePkr,
        'urgent': urgent,
        'status': status.name,
        'expiresAt': expiresAt.toIso8601String(),
        'checkInStatus': checkInStatus.name,
        'providerArrivedAt': providerArrivedAt?.toIso8601String(),
        'customerConfirmedArrivalAt':
            customerConfirmedArrivalAt?.toIso8601String(),
        'arrivalDisputeReason': arrivalDisputeReason,
        'startedAt': startedAt?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'cancelledById': cancelledById,
        'cancellationReason': cancellationReason,
        'acceptedPricePkr': acceptedPricePkr,
        'rescheduleRequest': rescheduleRequest?.toJson(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
        id: json['id'] as String,
        bookingCode: json['bookingCode'] as String,
        customerId: json['customerId'] as String,
        customerName: json['customerName'] as String,
        providerId: json['providerId'] as String,
        providerName: json['providerName'] as String,
        categoryId:
            ServiceCategoryId.values.byName(json['categoryId'] as String),
        description: json['description'] as String,
        photoNotes: List<String>.from(json['photoNotes'] as List? ?? const []),
        notes: json['notes'] as String? ?? '',
        specialInstructions: json['specialInstructions'] as String? ?? '',
        addressSnapshot: json['addressSnapshot'] as String,
        areaLabel: json['areaLabel'] as String,
        preferredStart: DateTime.parse(json['preferredStart'] as String),
        durationEstimateMinutes: json['durationEstimateMinutes'] as int,
        estimatedTravelChargePkr: json['estimatedTravelChargePkr'] as int? ?? 0,
        urgent: json['urgent'] as bool? ?? false,
        status: BookingStatus.values.byName(json['status'] as String),
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        checkInStatus:
            CheckInStatus.values.byName(json['checkInStatus'] as String),
        providerArrivedAt: json['providerArrivedAt'] != null
            ? DateTime.parse(json['providerArrivedAt'] as String)
            : null,
        customerConfirmedArrivalAt: json['customerConfirmedArrivalAt'] != null
            ? DateTime.parse(json['customerConfirmedArrivalAt'] as String)
            : null,
        arrivalDisputeReason: json['arrivalDisputeReason'] as String?,
        startedAt: json['startedAt'] != null
            ? DateTime.parse(json['startedAt'] as String)
            : null,
        completedAt: json['completedAt'] != null
            ? DateTime.parse(json['completedAt'] as String)
            : null,
        cancelledById: json['cancelledById'] as String?,
        cancellationReason: json['cancellationReason'] as String?,
        acceptedPricePkr: json['acceptedPricePkr'] as int?,
        rescheduleRequest: json['rescheduleRequest'] != null
            ? RescheduleRequest.fromJson(
                json['rescheduleRequest'] as Map<String, dynamic>,
              )
            : null,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

@immutable
class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.bookingId,
    required this.bookingCode,
    required this.payerId,
    required this.payerName,
    required this.payeeId,
    required this.payeeName,
    required this.method,
    required this.amountPkr,
    required this.gateway,
    required this.gatewayReference,
    required this.status,
    required this.createdAt,
    this.verifiedAt,
    this.recordedById,
  });

  final String id;
  final String bookingId;
  final String bookingCode;
  final String payerId;
  final String payerName;
  final String payeeId;
  final String payeeName;
  final PaymentMethod method;
  final int amountPkr;
  final String gateway;
  final String gatewayReference;
  final PaymentStatus status;
  final DateTime createdAt;
  final DateTime? verifiedAt;
  final String? recordedById;

  PaymentRecord copyWith({PaymentStatus? status}) => PaymentRecord(
        id: id,
        bookingId: bookingId,
        bookingCode: bookingCode,
        payerId: payerId,
        payerName: payerName,
        payeeId: payeeId,
        payeeName: payeeName,
        method: method,
        amountPkr: amountPkr,
        gateway: gateway,
        gatewayReference: gatewayReference,
        status: status ?? this.status,
        createdAt: createdAt,
        verifiedAt: verifiedAt,
        recordedById: recordedById,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'bookingCode': bookingCode,
        'payerId': payerId,
        'payerName': payerName,
        'payeeId': payeeId,
        'payeeName': payeeName,
        'method': method.name,
        'amountPkr': amountPkr,
        'gateway': gateway,
        'gatewayReference': gatewayReference,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'verifiedAt': verifiedAt?.toIso8601String(),
        'recordedById': recordedById,
      };

  factory PaymentRecord.fromJson(Map<String, dynamic> json) => PaymentRecord(
        id: json['id'] as String,
        bookingId: json['bookingId'] as String,
        bookingCode: json['bookingCode'] as String,
        payerId: json['payerId'] as String,
        payerName: json['payerName'] as String,
        payeeId: json['payeeId'] as String,
        payeeName: json['payeeName'] as String,
        method: PaymentMethod.values.byName(json['method'] as String),
        amountPkr: json['amountPkr'] as int,
        gateway: json['gateway'] as String,
        gatewayReference: json['gatewayReference'] as String,
        status: PaymentStatus.values.byName(json['status'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        verifiedAt: json['verifiedAt'] != null
            ? DateTime.parse(json['verifiedAt'] as String)
            : null,
        recordedById: json['recordedById'] as String?,
      );
}

@immutable
class ReceiptRecord {
  const ReceiptRecord({
    required this.id,
    required this.paymentId,
    required this.bookingId,
    required this.bookingCode,
    required this.receiptNumber,
    required this.customerName,
    required this.providerName,
    required this.serviceLabel,
    required this.method,
    required this.amountPkr,
    required this.statusLabel,
    required this.issuedAt,
  });

  final String id;
  final String paymentId;
  final String bookingId;
  final String bookingCode;
  final String receiptNumber;
  final String customerName;
  final String providerName;
  final String serviceLabel;
  final PaymentMethod method;
  final int amountPkr;
  final String statusLabel;
  final DateTime issuedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'paymentId': paymentId,
        'bookingId': bookingId,
        'bookingCode': bookingCode,
        'receiptNumber': receiptNumber,
        'customerName': customerName,
        'providerName': providerName,
        'serviceLabel': serviceLabel,
        'method': method.name,
        'amountPkr': amountPkr,
        'statusLabel': statusLabel,
        'issuedAt': issuedAt.toIso8601String(),
      };

  factory ReceiptRecord.fromJson(Map<String, dynamic> json) => ReceiptRecord(
        id: json['id'] as String,
        paymentId: json['paymentId'] as String,
        bookingId: json['bookingId'] as String,
        bookingCode: json['bookingCode'] as String,
        receiptNumber: json['receiptNumber'] as String,
        customerName: json['customerName'] as String,
        providerName: json['providerName'] as String,
        serviceLabel: json['serviceLabel'] as String,
        method: PaymentMethod.values.byName(json['method'] as String),
        amountPkr: json['amountPkr'] as int,
        statusLabel: json['statusLabel'] as String,
        issuedAt: DateTime.parse(json['issuedAt'] as String),
      );
}

@immutable
class ReviewRecord {
  const ReviewRecord({
    required this.id,
    required this.bookingId,
    required this.customerId,
    required this.customerName,
    required this.providerId,
    required this.rating,
    required this.comment,
    required this.moderationStatus,
    required this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String bookingId;
  final String customerId;
  final String customerName;
  final String providerId;
  final int rating;
  final String comment;
  final ModerationStatus moderationStatus;
  final DateTime createdAt;
  final DateTime? updatedAt;

  ReviewRecord copyWith({int? rating, String? comment, DateTime? updatedAt}) =>
      ReviewRecord(
        id: id,
        bookingId: bookingId,
        customerId: customerId,
        customerName: customerName,
        providerId: providerId,
        rating: rating ?? this.rating,
        comment: comment ?? this.comment,
        moderationStatus: moderationStatus,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'customerId': customerId,
        'customerName': customerName,
        'providerId': providerId,
        'rating': rating,
        'comment': comment,
        'moderationStatus': moderationStatus.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory ReviewRecord.fromJson(Map<String, dynamic> json) => ReviewRecord(
        id: json['id'] as String,
        bookingId: json['bookingId'] as String,
        customerId: json['customerId'] as String,
        customerName: json['customerName'] as String,
        providerId: json['providerId'] as String,
        rating: json['rating'] as int,
        comment: json['comment'] as String,
        moderationStatus:
            ModerationStatus.values.byName(json['moderationStatus'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : null,
      );
}

@immutable
class ComplaintDispute {
  const ComplaintDispute({
    required this.id,
    required this.bookingId,
    required this.bookingCode,
    required this.reporterId,
    required this.reporterName,
    required this.category,
    required this.description,
    this.attachmentNote,
    required this.status,
    this.adminResolution,
    required this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String bookingId;
  final String bookingCode;
  final String reporterId;
  final String reporterName;
  final DisputeCategory category;
  final String description;
  final String? attachmentNote;
  final DisputeStatus status;
  final String? adminResolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  ComplaintDispute copyWith({
    DisputeStatus? status,
    String? adminResolution,
    DateTime? resolvedAt,
  }) =>
      ComplaintDispute(
        id: id,
        bookingId: bookingId,
        bookingCode: bookingCode,
        reporterId: reporterId,
        reporterName: reporterName,
        category: category,
        description: description,
        attachmentNote: attachmentNote,
        status: status ?? this.status,
        adminResolution: adminResolution ?? this.adminResolution,
        createdAt: createdAt,
        resolvedAt: resolvedAt ?? this.resolvedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'bookingCode': bookingCode,
        'reporterId': reporterId,
        'reporterName': reporterName,
        'category': category.name,
        'description': description,
        'attachmentNote': attachmentNote,
        'status': status.name,
        'adminResolution': adminResolution,
        'createdAt': createdAt.toIso8601String(),
        'resolvedAt': resolvedAt?.toIso8601String(),
      };

  factory ComplaintDispute.fromJson(Map<String, dynamic> json) =>
      ComplaintDispute(
        id: json['id'] as String,
        bookingId: json['bookingId'] as String,
        bookingCode: json['bookingCode'] as String,
        reporterId: json['reporterId'] as String,
        reporterName: json['reporterName'] as String,
        category: DisputeCategory.values.byName(json['category'] as String),
        description: json['description'] as String,
        attachmentNote: json['attachmentNote'] as String?,
        status: DisputeStatus.values.byName(json['status'] as String),
        adminResolution: json['adminResolution'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        resolvedAt: json['resolvedAt'] != null
            ? DateTime.parse(json['resolvedAt'] as String)
            : null,
      );
}

@immutable
class NoShowReport {
  const NoShowReport({
    required this.id,
    required this.bookingId,
    required this.bookingCode,
    required this.reporterId,
    required this.reporterName,
    required this.reporterRole,
    required this.reportedUserId,
    required this.reportedUserName,
    required this.reason,
    required this.reviewStatus,
    this.adminFinding,
    this.warningIssuedAt,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String bookingCode;
  final String reporterId;
  final String reporterName;
  final UserRole reporterRole;
  final String reportedUserId;
  final String reportedUserName;
  final String reason;
  final NoShowReviewStatus reviewStatus;
  final String? adminFinding;
  final DateTime? warningIssuedAt;
  final DateTime createdAt;

  NoShowReport copyWith({
    NoShowReviewStatus? reviewStatus,
    String? adminFinding,
    DateTime? warningIssuedAt,
  }) =>
      NoShowReport(
        id: id,
        bookingId: bookingId,
        bookingCode: bookingCode,
        reporterId: reporterId,
        reporterName: reporterName,
        reporterRole: reporterRole,
        reportedUserId: reportedUserId,
        reportedUserName: reportedUserName,
        reason: reason,
        reviewStatus: reviewStatus ?? this.reviewStatus,
        adminFinding: adminFinding ?? this.adminFinding,
        warningIssuedAt: warningIssuedAt ?? this.warningIssuedAt,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingId': bookingId,
        'bookingCode': bookingCode,
        'reporterId': reporterId,
        'reporterName': reporterName,
        'reporterRole': reporterRole.name,
        'reportedUserId': reportedUserId,
        'reportedUserName': reportedUserName,
        'reason': reason,
        'reviewStatus': reviewStatus.name,
        'adminFinding': adminFinding,
        'warningIssuedAt': warningIssuedAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory NoShowReport.fromJson(Map<String, dynamic> json) => NoShowReport(
        id: json['id'] as String,
        bookingId: json['bookingId'] as String,
        bookingCode: json['bookingCode'] as String,
        reporterId: json['reporterId'] as String,
        reporterName: json['reporterName'] as String,
        reporterRole:
            UserRole.values.byName(json['reporterRole'] as String),
        reportedUserId: json['reportedUserId'] as String,
        reportedUserName: json['reportedUserName'] as String,
        reason: json['reason'] as String,
        reviewStatus:
            NoShowReviewStatus.values.byName(json['reviewStatus'] as String),
        adminFinding: json['adminFinding'] as String?,
        warningIssuedAt: json['warningIssuedAt'] != null
            ? DateTime.parse(json['warningIssuedAt'] as String)
            : null,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    this.relatedEntityId,
    this.readAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final NotificationType type;
  final String title;
  final String body;
  final String? relatedEntityId;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;

  AppNotification copyWith({DateTime? readAt}) => AppNotification(
        id: id,
        userId: userId,
        type: type,
        title: title,
        body: body,
        relatedEntityId: relatedEntityId,
        readAt: readAt ?? this.readAt,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'type': type.name,
        'title': title,
        'body': body,
        'relatedEntityId': relatedEntityId,
        'readAt': readAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        userId: json['userId'] as String,
        type: NotificationType.values.byName(json['type'] as String),
        title: json['title'] as String,
        body: json['body'] as String,
        relatedEntityId: json['relatedEntityId'] as String?,
        readAt: json['readAt'] != null
            ? DateTime.parse(json['readAt'] as String)
            : null,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

@immutable
class AdminAuditLog {
  const AdminAuditLog({
    required this.id,
    required this.adminId,
    required this.adminName,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.reason,
    required this.beforeAfter,
    required this.createdAt,
  });

  final String id;
  final String adminId;
  final String adminName;
  final String action;
  final String entityType;
  final String entityId;
  final String reason;
  final String beforeAfter;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'adminId': adminId,
        'adminName': adminName,
        'action': action,
        'entityType': entityType,
        'entityId': entityId,
        'reason': reason,
        'beforeAfter': beforeAfter,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) => AdminAuditLog(
        id: json['id'] as String,
        adminId: json['adminId'] as String,
        adminName: json['adminName'] as String,
        action: json['action'] as String,
        entityType: json['entityType'] as String,
        entityId: json['entityId'] as String,
        reason: json['reason'] as String,
        beforeAfter: json['beforeAfter'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

@immutable
class PlatformState {
  const PlatformState({
    required this.users,
    required this.providerProfiles,
    required this.categories,
    required this.addresses,
    required this.availabilityRules,
    required this.portfolioItems,
    required this.discounts,
    required this.bookings,
    required this.bookingEvents,
    required this.priceProposals,
    required this.payments,
    required this.receipts,
    required this.reviews,
    required this.favoriteMap, // customerId -> list of providerIds
    required this.disputes,
    required this.noShowReports,
    required this.notifications,
    required this.auditLogs,
    required this.policy,
    this.activeUserId,
    this.demoPasswordMap = const {}, // DEMO ONLY; never used in Firebase mode
  });

  final List<AppUser> users;
  final List<ProviderProfile> providerProfiles;
  final List<ServiceCategoryEntity> categories;
  final List<ServiceAddressEntity> addresses;
  final List<AvailabilityRules> availabilityRules;
  final List<PortfolioItem> portfolioItems;
  final List<DiscountOffer> discounts;
  final List<Booking> bookings;
  final List<BookingEvent> bookingEvents;
  final List<PriceProposal> priceProposals;
  final List<PaymentRecord> payments;
  final List<ReceiptRecord> receipts;
  final List<ReviewRecord> reviews;
  final Map<String, List<String>> favoriteMap;
  final List<ComplaintDispute> disputes;
  final List<NoShowReport> noShowReports;
  final List<AppNotification> notifications;
  final List<AdminAuditLog> auditLogs;
  final ConfigurablePolicy policy;
  final String? activeUserId;
  final Map<String, String> demoPasswordMap;

  AppUser? get activeUser {
    if (activeUserId == null) return null;
    for (final u in users) {
      if (u.id == activeUserId) return u;
    }
    return null;
  }

  PlatformState copyWith({
    List<AppUser>? users,
    List<ProviderProfile>? providerProfiles,
    List<ServiceCategoryEntity>? categories,
    List<ServiceAddressEntity>? addresses,
    List<AvailabilityRules>? availabilityRules,
    List<PortfolioItem>? portfolioItems,
    List<DiscountOffer>? discounts,
    List<Booking>? bookings,
    List<BookingEvent>? bookingEvents,
    List<PriceProposal>? priceProposals,
    List<PaymentRecord>? payments,
    List<ReceiptRecord>? receipts,
    List<ReviewRecord>? reviews,
    Map<String, List<String>>? favoriteMap,
    List<ComplaintDispute>? disputes,
    List<NoShowReport>? noShowReports,
    List<AppNotification>? notifications,
    List<AdminAuditLog>? auditLogs,
    ConfigurablePolicy? policy,
    String? activeUserId,
    bool clearActiveUser = false,
    Map<String, String>? demoPasswordMap,
  }) {
    return PlatformState(
      users: users ?? this.users,
      providerProfiles: providerProfiles ?? this.providerProfiles,
      categories: categories ?? this.categories,
      addresses: addresses ?? this.addresses,
      availabilityRules: availabilityRules ?? this.availabilityRules,
      portfolioItems: portfolioItems ?? this.portfolioItems,
      discounts: discounts ?? this.discounts,
      bookings: bookings ?? this.bookings,
      bookingEvents: bookingEvents ?? this.bookingEvents,
      priceProposals: priceProposals ?? this.priceProposals,
      payments: payments ?? this.payments,
      receipts: receipts ?? this.receipts,
      reviews: reviews ?? this.reviews,
      favoriteMap: favoriteMap ?? this.favoriteMap,
      disputes: disputes ?? this.disputes,
      noShowReports: noShowReports ?? this.noShowReports,
      notifications: notifications ?? this.notifications,
      auditLogs: auditLogs ?? this.auditLogs,
      policy: policy ?? this.policy,
      activeUserId: clearActiveUser ? null : (activeUserId ?? this.activeUserId),
      demoPasswordMap: demoPasswordMap ?? this.demoPasswordMap,
    );
  }

  Map<String, dynamic> toJson() => {
        'users': users.map((e) => e.toJson()).toList(),
        'providerProfiles': providerProfiles.map((e) => e.toJson()).toList(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'addresses': addresses.map((e) => e.toJson()).toList(),
        'availabilityRules': availabilityRules.map((e) => e.toJson()).toList(),
        'portfolioItems': portfolioItems.map((e) => e.toJson()).toList(),
        'discounts': discounts.map((e) => e.toJson()).toList(),
        'bookings': bookings.map((e) => e.toJson()).toList(),
        'bookingEvents': bookingEvents.map((e) => e.toJson()).toList(),
        'priceProposals': priceProposals.map((e) => e.toJson()).toList(),
        'payments': payments.map((e) => e.toJson()).toList(),
        'receipts': receipts.map((e) => e.toJson()).toList(),
        'reviews': reviews.map((e) => e.toJson()).toList(),
        'favoriteMap': favoriteMap,
        'disputes': disputes.map((e) => e.toJson()).toList(),
        'noShowReports': noShowReports.map((e) => e.toJson()).toList(),
        'notifications': notifications.map((e) => e.toJson()).toList(),
        'auditLogs': auditLogs.map((e) => e.toJson()).toList(),
        'policy': policyToJson(policy),
        'activeUserId': activeUserId,
        'demoPasswordMap': demoPasswordMap,
      };

  static Map<String, dynamic> policyToJson(ConfigurablePolicy policy) => {
          'maxAdvanceBookingDays': policy.maxAdvanceBookingDays,
          'pendingRequestExpiryHours': policy.pendingRequestExpiryHours,
          'cancellationCutoffHours': policy.cancellationCutoffHours,
          'cancellationFeePkr': policy.cancellationFeePkr,
          'rescheduleNoticeHours': policy.rescheduleNoticeHours,
          'reviewEditWindowHours': policy.reviewEditWindowHours,
          'dualCheckInConfirmationEnabled':
              policy.dualCheckInConfirmationEnabled,
          'checkInDisagreementTimeoutMinutes':
              policy.checkInDisagreementTimeoutMinutes,
          'defaultServiceBufferMinutes': policy.defaultServiceBufferMinutes,
          'defaultMinimumGapMinutes': policy.defaultMinimumGapMinutes,
          'digitalPaymentsEnabled': policy.digitalPaymentsEnabled,
          'paymentGatewayName': policy.paymentGatewayName,
        };

  /// Missing values keep their defaults.
  static ConfigurablePolicy policyFromJson(Map<String, dynamic> p) =>
      ConfigurablePolicy(
        maxAdvanceBookingDays: p['maxAdvanceBookingDays'] as int? ?? 30,
        pendingRequestExpiryHours:
            p['pendingRequestExpiryHours'] as int? ?? 24,
        cancellationCutoffHours: p['cancellationCutoffHours'] as int? ?? 2,
        cancellationFeePkr: p['cancellationFeePkr'] as int? ?? 0,
        rescheduleNoticeHours: p['rescheduleNoticeHours'] as int? ?? 2,
        reviewEditWindowHours: p['reviewEditWindowHours'] as int? ?? 48,
        dualCheckInConfirmationEnabled:
            p['dualCheckInConfirmationEnabled'] as bool? ?? true,
        checkInDisagreementTimeoutMinutes:
            p['checkInDisagreementTimeoutMinutes'] as int? ?? 30,
        defaultServiceBufferMinutes:
            p['defaultServiceBufferMinutes'] as int? ?? 30,
        defaultMinimumGapMinutes: p['defaultMinimumGapMinutes'] as int? ?? 30,
        digitalPaymentsEnabled: p['digitalPaymentsEnabled'] as bool? ?? false,
        paymentGatewayName:
            p['paymentGatewayName'] as String? ?? 'Unconfigured',
      );

  factory PlatformState.fromJson(Map<String, dynamic> json) {
    final p = json['policy'] as Map<String, dynamic>? ?? const {};
    final favRaw = json['favoriteMap'] as Map<String, dynamic>? ?? const {};
    final pwdRaw = json['demoPasswordMap'] as Map<String, dynamic>? ?? const {};
    return PlatformState(
      users: (json['users'] as List)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList(),
      providerProfiles: (json['providerProfiles'] as List)
          .map((e) => ProviderProfile.fromJson(e as Map<String, dynamic>))
          .toList(),
      categories: (json['categories'] as List)
          .map((e) => ServiceCategoryEntity.fromJson(e as Map<String, dynamic>))
          .toList(),
      addresses: (json['addresses'] as List)
          .map((e) => ServiceAddressEntity.fromJson(e as Map<String, dynamic>))
          .toList(),
      availabilityRules: (json['availabilityRules'] as List)
          .map((e) => AvailabilityRules.fromJson(e as Map<String, dynamic>))
          .toList(),
      portfolioItems: (json['portfolioItems'] as List)
          .map((e) => PortfolioItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      discounts: (json['discounts'] as List)
          .map((e) => DiscountOffer.fromJson(e as Map<String, dynamic>))
          .toList(),
      bookings: (json['bookings'] as List)
          .map((e) => Booking.fromJson(e as Map<String, dynamic>))
          .toList(),
      bookingEvents: (json['bookingEvents'] as List)
          .map((e) => BookingEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      priceProposals: (json['priceProposals'] as List)
          .map((e) => PriceProposal.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: (json['payments'] as List)
          .map((e) => PaymentRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      receipts: (json['receipts'] as List)
          .map((e) => ReceiptRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      reviews: (json['reviews'] as List)
          .map((e) => ReviewRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      favoriteMap: favRaw.map(
        (k, v) => MapEntry(k, List<String>.from(v as List)),
      ),
      disputes: (json['disputes'] as List)
          .map((e) => ComplaintDispute.fromJson(e as Map<String, dynamic>))
          .toList(),
      noShowReports: (json['noShowReports'] as List)
          .map((e) => NoShowReport.fromJson(e as Map<String, dynamic>))
          .toList(),
      notifications: (json['notifications'] as List)
          .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
          .toList(),
      auditLogs: (json['auditLogs'] as List)
          .map((e) => AdminAuditLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      policy: policyFromJson(p),
      activeUserId: json['activeUserId'] as String?,
      demoPasswordMap: pwdRaw.map((k, v) => MapEntry(k, v as String)),
    );
  }
}
