class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.staffId,
    required this.staffName,
    required this.checkedInAt,
    this.pending = false,
  });

  factory AttendanceRecord.fromJson(
    Map<String, dynamic> json, {
    bool pending = false,
  }) =>
      AttendanceRecord(
        id: json['id'] as String,
        staffId: json['staffId'] as String,
        staffName: json['staffName'] as String,
        checkedInAt: DateTime.parse(json['checkedInAt'] as String).toLocal(),
        pending: pending,
      );

  /// Created on the phone, and the same on every retry.
  final String id;
  final String staffId;
  final String staffName;
  final DateTime checkedInAt;

  /// True while the record exists only on this phone.
  final bool pending;

  Map<String, dynamic> toJson() => {
        'id': id,
        'staffId': staffId,
        'staffName': staffName,
        'checkedInAt': checkedInAt.toUtc().toIso8601String(),
      };
}
