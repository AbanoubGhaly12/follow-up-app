import 'package:equatable/equatable.dart';

enum FollowupType { phone, visit, churchMeeting, onlineCall, birthday, condolence, message, greeting, image, other, unSpecified }

class FollowupModel extends Equatable {
  final String id;
  final String familyId;
  final String? familyName;
  final String? memberId;
  final String? memberName;
  final DateTime followupDate;
  final String notes;
  final FollowupType type;
  final String? userUid;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FollowupModel({
    required this.id,
    required this.familyId,
    this.familyName,
    this.memberId,
    this.memberName,
    required this.followupDate,
    required this.notes,
    required this.type,
    this.userUid,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  List<Object?> get props => [
    id,
    familyId,
    familyName,
    memberId,
    memberName,
    followupDate,
    notes,
    type,
    userUid,
    createdAt,
    updatedAt,
  ];

  factory FollowupModel.fromMap(Map<String, dynamic> map) {
    return FollowupModel(
      id: map['id'] as String,
      familyId: map['family_id'] as String,
      familyName: map['family_name'] as String?,
      memberId: map['member_id'] as String?,
      memberName: map['member_name'] as String?,
      followupDate: DateTime.parse(map['followup_date'] as String),
      notes: map['notes'] as String,
      type: FollowupType.values.firstWhere(
        (e) => e.toString().split('.').last == map['type'],
        orElse: () => FollowupType.unSpecified,
      ),
      userUid: map['user_uid'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'family_id': familyId,
      'family_name': familyName,
      'member_id': memberId,
      'member_name': memberName,
      'followup_date': followupDate.toIso8601String(),
      'notes': notes,
      'type': type.toString().split('.').last,
      'user_uid': userUid,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'family_id': familyId,
      'family_name': familyName,
      'member_id': memberId,
      'member_name': memberName,
      'followup_date': followupDate.toIso8601String(),
      'notes': notes,
      'type': type.toString().split('.').last,
      'user_uid': userUid,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory FollowupModel.fromFirestore(String id, Map<String, dynamic> map) {
    return FollowupModel(
      id: id,
      familyId: map['family_id'] as String? ?? '',
      familyName: map['family_name'] as String?,
      memberId: map['member_id'] as String?,
      memberName: map['member_name'] as String?,
      followupDate: DateTime.parse(map['followup_date'] as String),
      notes: map['notes'] as String? ?? '',
      type: FollowupType.values.firstWhere(
        (e) => e.toString().split('.').last == map['type'],
        orElse: () => FollowupType.unSpecified,
      ),
      userUid: map['user_uid'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  FollowupModel copyWith({
    String? id,
    String? familyId,
    String? familyName,
    String? memberId,
    String? memberName,
    DateTime? followupDate,
    String? notes,
    FollowupType? type,
    String? userUid,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FollowupModel(
      id: id ?? this.id,
      familyId: familyId ?? this.familyId,
      familyName: familyName ?? this.familyName,
      memberId: memberId ?? this.memberId,
      memberName: memberName ?? this.memberName,
      followupDate: followupDate ?? this.followupDate,
      notes: notes ?? this.notes,
      type: type ?? this.type,
      userUid: userUid ?? this.userUid,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
