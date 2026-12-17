import 'package:equatable/equatable.dart';

enum DoseStatus { taken, skipped, pending }

class Reminder extends Equatable {
  final int? id;
  final int? familyMemberId;
  final int medicationId;
  final String medicationName;
  final String time;
  final List<int> daysOfWeek;
  final bool isActive;
  final int dosageAmount;
  final DateTime createdAt;

  const Reminder(
      {this.id,
      this.familyMemberId,
      required this.medicationId,
      required this.medicationName,
      required this.time,
      required this.daysOfWeek,
      this.isActive = true,
      this.dosageAmount = 1,
      required this.createdAt});

  bool get isToday => daysOfWeek.contains(DateTime.now().weekday);

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
        id: json['id'],
        familyMemberId: json['familyMemberId'] ?? json['family_member_id'],
        medicationId: json['medication_id'],
        medicationName: json['medication_name'] ?? '',
        time: json['time'],
        daysOfWeek: List<int>.from(json['days_of_week'] ?? []),
        isActive: json['is_active'] ?? true,
        dosageAmount: json['dosage_amount'] ?? 1,
        createdAt: DateTime.parse(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'family_member_id': familyMemberId,
        'medication_id': medicationId,
        'time': time,
        'days_of_week': daysOfWeek,
        'is_active': isActive,
        'dosage_amount': dosageAmount,
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [id, medicationId, time, familyMemberId];
}

class DoseLog extends Equatable {
  final int? id;
  final int reminderId;
  final DoseStatus status;
  final DateTime loggedAt;
  final String? notes;

  const DoseLog(
      {this.id,
      required this.reminderId,
      required this.status,
      required this.loggedAt,
      this.notes});

  factory DoseLog.fromJson(Map<String, dynamic> json) => DoseLog(
        id: json['id'],
        reminderId: json['reminder_id'],
        status: DoseStatus.values.firstWhere((s) => s.name == json['status'],
            orElse: () => DoseStatus.pending),
        loggedAt: DateTime.parse(json['logged_at']),
        notes: json['notes'],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'reminder_id': reminderId,
        'status': status.name,
        'logged_at': loggedAt.toIso8601String(),
        'notes': notes,
      };

  @override
  List<Object?> get props => [id, reminderId, loggedAt];
}
