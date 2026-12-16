import 'package:cloud_firestore/cloud_firestore.dart';

enum AttendanceStatus { expected, checkedIn, checkedOut, absent, cancelled }

class Attendance {
  const Attendance({
    required this.commitmentId,
    required this.userId,
    required this.status,
    required this.qrToken,
    this.checkInAt,
    this.checkOutAt,
    this.volunteerHours = 0,
  });

  final String commitmentId;
  final String userId;
  final AttendanceStatus status;
  final String qrToken;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final double volunteerHours;

  static double calculateVolunteerHours(DateTime start, DateTime end) {
    if (!end.isAfter(start)) {
      throw ArgumentError.value(end, 'end', 'La fin doit suivre le début.');
    }
    return end.difference(start).inMinutes / 60;
  }

  factory Attendance.fromMap(String commitmentId, Map<String, dynamic> data) {
    final userId = data['userId'];
    final status = AttendanceStatus.values.where(
      (value) => value.name == data['status'],
    );
    final token = data['qrToken'];
    if (userId is! String || status.isEmpty || token is! String) {
      throw const FormatException('Les données de présence sont invalides.');
    }
    return Attendance(
      commitmentId: commitmentId,
      userId: userId,
      status: status.single,
      qrToken: token,
      checkInAt: _date(data['checkInAt']),
      checkOutAt: _date(data['checkOutAt']),
      volunteerHours: (data['volunteerHours'] as num?)?.toDouble() ?? 0,
    );
  }

  static DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return null;
  }
}
