import 'package:equatable/equatable.dart';

class AttendanceRecord extends Equatable {
  const AttendanceRecord({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
  });

  /// Company-calendar date in YYYY-MM-DD format.
  final String date;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final String status;

  @override
  List<Object?> get props => [date, checkIn, checkOut, status];
}
