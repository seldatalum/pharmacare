import 'package:equatable/equatable.dart';

class User extends Equatable {
  final int? id;
  final String name;
  final String email;
  final String? phone;
  final DateTime? birthDate;
  final String? avatarUrl;
  final DateTime createdAt;

  const User({this.id, required this.name, required this.email, this.phone, this.birthDate, this.avatarUrl, required this.createdAt});

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'], name: json['name'], email: json['email'], phone: json['phone'],
    birthDate: json['birth_date'] != null ? DateTime.parse(json['birth_date']) : null,
    avatarUrl: json['avatar_url'], createdAt: DateTime.parse(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'email': email, 'phone': phone,
    'birth_date': birthDate?.toIso8601String(), 'avatar_url': avatarUrl,
    'created_at': createdAt.toIso8601String(),
  };

  @override
  List<Object?> get props => [id, email];
}

enum FamilyRelation { self, mother, father, child, spouse, other }

extension FamilyRelationExtension on FamilyRelation {
  String get label {
    switch (this) {
      case FamilyRelation.self: return 'Ben';
      case FamilyRelation.mother: return 'Anne';
      case FamilyRelation.father: return 'Baba';
      case FamilyRelation.child: return 'Çocuk';
      case FamilyRelation.spouse: return 'Eş';
      case FamilyRelation.other: return 'Diğer';
    }
  }
}

class FamilyMember extends Equatable {
  final int? id;
  final int userId;
  final String name;
  final FamilyRelation relation;
  final DateTime? birthDate;
  final String? notes;
  final DateTime createdAt;

  const FamilyMember({this.id, required this.userId, required this.name, required this.relation, this.birthDate, this.notes, required this.createdAt});

  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
    id: json['id'], userId: json['user_id'], name: json['name'],
    relation: FamilyRelation.values.firstWhere((r) => r.name == json['relation'], orElse: () => FamilyRelation.other),
    birthDate: json['birth_date'] != null ? DateTime.parse(json['birth_date']) : null,
    notes: json['notes'], createdAt: DateTime.parse(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id, 'user_id': userId, 'name': name, 'relation': relation.name,
    'birth_date': birthDate?.toIso8601String(), 'notes': notes,
    'created_at': createdAt.toIso8601String(),
  };

  @override
  List<Object?> get props => [id, userId, name];
}
