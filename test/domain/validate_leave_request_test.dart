import 'package:flutter_test/flutter_test.dart';
import 'package:hrmsapp/domain/entities/leave_balance.dart';
import 'package:hrmsapp/domain/entities/leave_request.dart';
import 'package:hrmsapp/domain/usecases/validate_leave_request.dart';

void main() {
  const validate = ValidateLeaveRequest();
  const balance = LeaveBalance(
    casual: LeaveTypeBalance(total: 12, approved: 2, pending: 1, available: 9),
    sick: LeaveTypeBalance(total: 10, approved: 1, pending: 0, available: 9),
  );
  final today = DateTime(2026, 12, 16);
  final futureRequest = LeaveRequest(
    id: 'LEAVE-1',
    employeeId: 'EMP-1001',
    type: LeaveType.casual,
    startDate: DateTime(2026, 12, 20),
    endDate: DateTime(2026, 12, 21),
    numberOfDays: 2,
    reason: 'Family event upcoming',
    status: 'pending',
    submittedAt: DateTime(2026, 12, 1),
  );

  LeaveRequestInput input(
    DateTime start,
    DateTime end, {
    String reason = 'Family visit for a wedding',
  }) => LeaveRequestInput(
    type: LeaveType.casual,
    startDate: start,
    endDate: end,
    reason: reason,
  );

  test('counts both start and end dates inclusively', () {
    final error = validate(
      input: input(DateTime(2026, 12, 22), DateTime(2026, 12, 24)),
      balance: balance,
      existing: [futureRequest],
      today: today,
    );
    expect(error, isNull);
    final overBalance = validate(
      input: input(DateTime(2026, 12, 22), DateTime(2026, 12, 31)),
      balance: balance,
      existing: [futureRequest],
      today: today,
    );
    expect(overBalance, contains('10 days'));
  });

  test('rejects an overlapping pending request and approved ranges', () {
    final pendingError = validate(
      input: input(DateTime(2026, 12, 21), DateTime(2026, 12, 23)),
      balance: balance,
      existing: [futureRequest],
      today: today,
    );
    expect(pendingError, contains('overlap'));
    final approved = LeaveRequest(
      id: 'LEAVE-2',
      employeeId: 'EMP-1001',
      type: LeaveType.sick,
      startDate: futureRequest.startDate,
      endDate: futureRequest.endDate,
      numberOfDays: 2,
      reason: 'Approved',
      status: 'approved',
      submittedAt: today,
    );
    expect(
      validate(
        input: input(DateTime(2026, 12, 20), DateTime(2026, 12, 20)),
        balance: balance,
        existing: [approved],
        today: today,
      ),
      contains('overlap'),
    );
  });

  test('rejects reversed dates, past dates and short trimmed reasons', () {
    expect(
      validate(
        input: input(DateTime(2026, 12, 22), DateTime(2026, 12, 21)),
        balance: balance,
        existing: [],
        today: today,
      ),
      contains('End date'),
    );
    expect(
      validate(
        input: input(DateTime(2026, 12, 15), DateTime(2026, 12, 15)),
        balance: balance,
        existing: [],
        today: today,
      ),
      contains('past'),
    );
    expect(
      validate(
        input: input(
          DateTime(2026, 12, 22),
          DateTime(2026, 12, 22),
          reason: '   short  ',
        ),
        balance: balance,
        existing: [],
        today: today,
      ),
      contains('10 non-whitespace'),
    );
  });
}
