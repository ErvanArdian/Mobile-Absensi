enum AttendanceType { checkIn, checkOut }

enum LeaveType { sick, vacation }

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
