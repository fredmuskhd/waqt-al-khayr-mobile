/// Statut de présence d'un bénévole.
enum AttendanceStatus {
  present('present'),
  absent('absent');

  final String value;
  const AttendanceStatus(this.value);

  static AttendanceStatus fromValue(String value) =>
      AttendanceStatus.values.firstWhere((e) => e.value == value);
}

/// Présence d'un bénévole à une mission.
/// Stockée dans la collection Firestore `attendance`.
class Attendance {
  final String id;
  final String commitmentId;
  final String qrCodeToken; // unique, encodé dans le QR Code
  final DateTime? checkIn; // heure d'arrivée
  final DateTime? checkOut; // heure de départ
  final AttendanceStatus? status; // null tant que non scanné

  const Attendance({
    required this.id,
    required this.commitmentId,
    required this.qrCodeToken,
    this.checkIn,
    this.checkOut,
    this.status,
  });

  /// Heures de bénévolat réellement effectuées.
  /// Vaut 0 tant que l'arrivée et le départ ne sont pas tous deux enregistrés.
  double get workedHours {
    if (checkIn == null || checkOut == null) return 0;
    return checkOut!.difference(checkIn!).inMinutes / 60;
  }

  Attendance copyWith({
    DateTime? checkIn,
    DateTime? checkOut,
    AttendanceStatus? status,
  }) {
    return Attendance(
      id: id,
      commitmentId: commitmentId,
      qrCodeToken: qrCodeToken,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      status: status ?? this.status,
    );
  }

  factory Attendance.fromMap(String id, Map<String, dynamic> map) {
    final rawStatus = map['attendance_status'] as String?;
    return Attendance(
      id: id,
      commitmentId: map['commitment_id'] as String,
      qrCodeToken: map['qr_code_token'] as String,
      checkIn: _toDateOrNull(map['check_in']),
      checkOut: _toDateOrNull(map['check_out']),
      status: rawStatus == null ? null : AttendanceStatus.fromValue(rawStatus),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'commitment_id': commitmentId,
      'qr_code_token': qrCodeToken,
      'check_in': checkIn,
      'check_out': checkOut,
      'attendance_status': status?.value,
    };
  }
}

/// Accepte null, un DateTime, un texte ISO ou un Timestamp Firestore.
DateTime? _toDateOrNull(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.parse(value);
  return value.toDate() as DateTime; // Timestamp Firestore
}