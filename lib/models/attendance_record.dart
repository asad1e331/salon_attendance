class AttendanceRecord {
  const AttendanceRecord({
    required this.staffId,
    required this.staffName,
    required this.checkedInAt,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        staffId: json['staffId'] as String,
        staffName: json['staffName'] as String,
        checkedInAt: DateTime.parse(json['checkedInAt'] as String).toLocal(),
      );

  final String staffId;
  final String staffName;
  final DateTime checkedInAt;
}
