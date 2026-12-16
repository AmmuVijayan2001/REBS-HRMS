import 'dart:convert';

import '../../domain/entities/leave_balance.dart';

class LeaveBalanceModel extends LeaveBalance {
  const LeaveBalanceModel({required super.casual, required super.sick});

  factory LeaveBalanceModel.fromJson(Map<String, dynamic> json) {
    final balances = Map<String, dynamic>.from(json['balances'] as Map);
    return LeaveBalanceModel(
      casual: _typeBalance(
        Map<String, dynamic>.from(balances['casual'] as Map),
      ),
      sick: _typeBalance(Map<String, dynamic>.from(balances['sick'] as Map)),
    );
  }

  factory LeaveBalanceModel.fromStoredJson(String json) {
    final map = Map<String, dynamic>.from(jsonDecode(json) as Map);
    return LeaveBalanceModel(
      casual: _typeBalance(Map<String, dynamic>.from(map['casual'] as Map)),
      sick: _typeBalance(Map<String, dynamic>.from(map['sick'] as Map)),
    );
  }

  Map<String, dynamic> toStoredJson() => {
    'casual': _typeBalanceJson(casual),
    'sick': _typeBalanceJson(sick),
  };

  static LeaveTypeBalance _typeBalance(Map<String, dynamic> json) =>
      LeaveTypeBalance(
        total: (json['total'] as num).toInt(),
        approved: (json['approved'] as num).toInt(),
        pending: (json['pending'] as num).toInt(),
        available: (json['available'] as num).toInt(),
      );

  static Map<String, int> _typeBalanceJson(LeaveTypeBalance balance) => {
    'total': balance.total,
    'approved': balance.approved,
    'pending': balance.pending,
    'available': balance.available,
  };
}
