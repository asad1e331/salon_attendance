enum LeaveStatus { pending, approved, rejected }

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.staffId,
    required this.staffName,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
  });

  factory LeaveRequest.fromJson(Map<String, dynamic> json) => LeaveRequest(
        id: json['id'] as String,
        staffId: json['staffId'] as String,
        staffName: json['staffName'] as String,
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: DateTime.parse(json['endDate'] as String),
        reason: json['reason'] as String,
        status: _status(json['status'] as String),
      );

  final String id;
  final String staffId;
  final String staffName;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final LeaveStatus status;

  static LeaveStatus _status(String value) {
    for (final status in LeaveStatus.values) {
      if (status.name == value) return status;
    }
    throw FormatException('Unknown leave status: $value');
  }
}
