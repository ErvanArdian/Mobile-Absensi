enum AttendanceType { checkIn, checkOut }

enum LeaveType { sick, vacation }

enum OvertimeStatus {
  pending,
  approvedByEmployee,
  rejectedByEmployee;

  String get value {
    switch (this) {
      case OvertimeStatus.pending:
        return 'pending';
      case OvertimeStatus.approvedByEmployee:
        return 'approved_by_employee';
      case OvertimeStatus.rejectedByEmployee:
        return 'rejected_by_employee';
    }
  }

  static OvertimeStatus fromString(String status) {
    switch (status) {
      case 'approved_by_employee':
        return OvertimeStatus.approvedByEmployee;
      case 'rejected_by_employee':
        return OvertimeStatus.rejectedByEmployee;
      default:
        return OvertimeStatus.pending;
    }
  }

  String get displayName {
    switch (this) {
      case OvertimeStatus.pending:
        return 'Menunggu Persetujuan';
      case OvertimeStatus.approvedByEmployee:
        return 'Disetujui';
      case OvertimeStatus.rejectedByEmployee:
        return 'Ditolak';
    }
  }
}

class AttendanceRecord {
  AttendanceRecord({
    required this.employeeName,
    required this.type,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.note,
  });

  final String employeeName;
  final AttendanceType type;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final String note;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      employeeName: json['employee_name'] as String? ?? 'Unknown',
      type: json['type'] == 'checkOut'
          ? AttendanceType.checkOut
          : AttendanceType.checkIn,
      timestamp: DateTime.parse(json['created_at'] as String).toLocal(),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      note: json['note'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'employee_name': employeeName,
      'type': type == AttendanceType.checkIn ? 'checkIn' : 'checkOut',
      'latitude': latitude,
      'longitude': longitude,
      'note': note,
      // created_at is handled by DB defaults, but can be sent if needed
    };
  }
}

class LeaveRequest {
  LeaveRequest({
    required this.id,
    required this.employeeName,
    required this.type,
    required this.reason,
    required this.submittedAt,
    required this.startDate,
    required this.status,
    this.endDate,
  });

  final int id;
  final String employeeName;
  final LeaveType type;
  final String reason;
  final DateTime submittedAt;
  final DateTime startDate;
  final DateTime? endDate;
  final String status; // 'pending', 'approved', 'rejected'

  factory LeaveRequest.fromJson(Map<String, dynamic> json) {
    return LeaveRequest(
      id: json['id'] as int,
      employeeName: json['employee_name'] as String? ?? 'Unknown',
      type: json['type'] == 'vacation' ? LeaveType.vacation : LeaveType.sick,
      reason: json['reason'] as String? ?? '',
      submittedAt: DateTime.parse(json['created_at'] as String).toLocal(),
      startDate: DateTime.parse(json['start_date'] as String).toLocal(),
      status: json['status'] as String? ?? 'pending',
      endDate: json['end_date'] != null
          ? DateTime.parse(json['end_date'] as String).toLocal()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'employee_name': employeeName,
      'type': type == LeaveType.sick ? 'sick' : 'vacation',
      'reason': reason,
      'start_date': startDate.toUtc().toIso8601String(),
      'end_date': endDate?.toUtc().toIso8601String(),
      'status': status,
    };
  }
}


class Employee {
  Employee({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.phone,
    this.address,
    this.photoUrl,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String role;
  final String? email;
  final String? phone;
  final String? address;
  final String? photoUrl;
  final DateTime createdAt;

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: json['id'] as int,
      name: json['name'] as String,
      role: json['role'] as String? ?? 'staff',
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      photoUrl: json['photo_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'role': role,
      'email': email,
      'phone': phone,
      'address': address,
      'photo_url': photoUrl,
    };
  }
}

class AttendanceStats {
  AttendanceStats({
    required this.totalEmployees,
    required this.presentToday,
    required this.absentToday,
    required this.onLeaveToday,
    required this.lateToday,
  });

  final int totalEmployees;
  final int presentToday;
  final int absentToday;
  final int onLeaveToday;
  final int lateToday;
}

class OvertimeRequest {
  OvertimeRequest({
    required this.id,
    required this.employeeName,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.taskDescription,
    required this.status,
    required this.createdByAdmin,
    required this.createdAt,
    this.respondedAt,
  });

  final int id;
  final String employeeName;
  final DateTime date;
  final String startTime; // Format: "HH:mm:ss"
  final String endTime; // Format: "HH:mm:ss"
  final String taskDescription;
  final OvertimeStatus status;
  final String createdByAdmin;
  final DateTime createdAt;
  final DateTime? respondedAt;

  factory OvertimeRequest.fromJson(Map<String, dynamic> json) {
    return OvertimeRequest(
      id: json['id'] as int,
      employeeName: json['employee_name'] as String,
      date: DateTime.parse(json['date'] as String),
      startTime: json['start_time'] as String,
      endTime: json['end_time'] as String,
      taskDescription: json['task_description'] as String,
      status: OvertimeStatus.fromString(json['status'] as String),
      createdByAdmin: json['created_by_admin'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      respondedAt: json['responded_at'] != null
          ? DateTime.parse(json['responded_at'] as String).toLocal()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'employee_name': employeeName,
      'date': date.toIso8601String().split('T')[0], // YYYY-MM-DD only
      'start_time': startTime,
      'end_time': endTime,
      'task_description': taskDescription,
      'status': status.value,
      'created_by_admin': createdByAdmin,
    };
  }

  // Helper method to get formatted time display
  String get timeRange => '$startTime - $endTime';

  // Helper method to check if overtime is today
  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  // Helper method to check if date is weekend
  bool get isWeekend {
    return date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
  }
}
