/// Domain models for the Equb ledger.
library;

import '../core/dates.dart';

enum EqubFrequency {
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly'),
  monthly('monthly', 'Monthly');

  const EqubFrequency(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static EqubFrequency fromDb(String value) => values.firstWhere(
    (EqubFrequency f) => f.dbValue == value,
    orElse: () => EqubFrequency.weekly,
  );

  DateTime addTo(DateTime from, int cycles) => switch (this) {
    EqubFrequency.daily => from.add(Duration(days: cycles)),
    EqubFrequency.weekly => from.add(Duration(days: cycles * 7)),
    EqubFrequency.monthly => addMonths(from, cycles),
  };
}

class Member {
  const Member({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.note,
    required this.archived,
    required this.createdAt,
  });

  final int id;
  final String fullName;
  final String phone;
  final String? note;
  final bool archived;
  final DateTime createdAt;

  String get initials {
    final List<String> parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  factory Member.fromMap(Map<String, Object?> map) => Member(
    id: map['id'] as int,
    fullName: map['full_name'] as String,
    phone: map['phone'] as String,
    note: map['note'] as String?,
    archived: (map['archived'] as int? ?? 0) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'full_name': fullName,
    'phone': phone,
    'note': note,
    'archived': archived ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Member copyWith({
    String? fullName,
    String? phone,
    String? note,
    bool? archived,
  }) => Member(
    id: id,
    fullName: fullName ?? this.fullName,
    phone: phone ?? this.phone,
    note: note ?? this.note,
    archived: archived ?? this.archived,
    createdAt: createdAt,
  );
}

class EqubGroup {
  const EqubGroup({
    required this.id,
    required this.name,
    required this.amountCents,
    required this.frequency,
    required this.startDate,
    required this.totalCycles,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final String name;

  /// Contribution for one full share in one cycle, in santim.
  final int amountCents;
  final EqubFrequency frequency;
  final DateTime startDate;

  /// One cycle = one full payout ticket.
  final int totalCycles;
  final String status; // active | completed
  final DateTime createdAt;

  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';

  factory EqubGroup.fromMap(Map<String, Object?> map) => EqubGroup(
    id: map['id'] as int,
    name: map['name'] as String,
    amountCents: map['amount_cents'] as int,
    frequency: EqubFrequency.fromDb(map['frequency'] as String),
    startDate: DateTime.fromMillisecondsSinceEpoch(map['start_date'] as int),
    totalCycles: map['total_cycles'] as int,
    status: map['status'] as String? ?? 'active',
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'name': name,
    'amount_cents': amountCents,
    'frequency': frequency.dbValue,
    'start_date': startDate.millisecondsSinceEpoch,
    'total_cycles': totalCycles,
    'status': status,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  EqubGroup copyWith({
    String? name,
    int? amountCents,
    EqubFrequency? frequency,
    DateTime? startDate,
    int? totalCycles,
    String? status,
  }) => EqubGroup(
    id: id,
    name: name ?? this.name,
    amountCents: amountCents ?? this.amountCents,
    frequency: frequency ?? this.frequency,
    startDate: startDate ?? this.startDate,
    totalCycles: totalCycles ?? this.totalCycles,
    status: status ?? this.status,
    createdAt: createdAt,
  );
}

class Membership {
  const Membership({
    required this.id,
    required this.equbId,
    required this.memberId,
    required this.share,
    required this.pairId,
    required this.wonUnits,
    required this.createdAt,
    required this.memberName,
    required this.memberPhone,
    required this.memberNote,
  });

  final int id;
  final int equbId;
  final int memberId;

  /// 0.5, 1 or 2 full shares.
  final double share;

  /// Half-share partner membership id, when [share] is 0.5.
  final int? pairId;

  /// Payout half-units already consumed (a full win consumes 2).
  final int wonUnits;
  final DateTime createdAt;

  // Joined member details for cheap display.
  final String memberName;
  final String memberPhone;
  final String? memberNote;

  int get shareUnits => (share * 2).round();
  int get remainingUnits => shareUnits - wonUnits;
  bool get isHalf => shareUnits == 1;
  bool get hasWon => wonUnits > 0;

  String get shareLabel => switch (share) {
    0.5 => 'Half share',
    2.0 => 'Double share',
    _ => 'Full share',
  };

  String get initials {
    final List<String> parts = memberName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  int expectedCents(int amountCents) => (amountCents * share).round();

  factory Membership.fromMap(Map<String, Object?> map) => Membership(
    id: map['id'] as int,
    equbId: map['equb_id'] as int,
    memberId: map['member_id'] as int,
    share: (map['share'] as num).toDouble(),
    pairId: map['pair_id'] as int?,
    wonUnits: map['won_units'] as int? ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    memberName: map['member_name'] as String? ?? '',
    memberPhone: map['member_phone'] as String? ?? '',
    memberNote: map['member_note'] as String?,
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'equb_id': equbId,
    'member_id': memberId,
    'share': share,
    'pair_id': pairId,
    'won_units': wonUnits,
    'created_at': createdAt.millisecondsSinceEpoch,
  };
}

class EqubCycle {
  const EqubCycle({
    required this.id,
    required this.equbId,
    required this.cycleNumber,
    required this.dueDate,
    required this.status,
    required this.drawnAt,
  });

  final int id;
  final int equbId;
  final int cycleNumber;
  final DateTime dueDate;
  final String status; // open | drawn
  final DateTime? drawnAt;

  bool get isDrawn => status == 'drawn';

  factory EqubCycle.fromMap(Map<String, Object?> map) => EqubCycle(
    id: map['id'] as int,
    equbId: map['equb_id'] as int,
    cycleNumber: map['cycle_number'] as int,
    dueDate: DateTime.fromMillisecondsSinceEpoch(map['due_date'] as int),
    status: map['status'] as String? ?? 'open',
    drawnAt: map['drawn_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(map['drawn_at'] as int),
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'equb_id': equbId,
    'cycle_number': cycleNumber,
    'due_date': dueDate.millisecondsSinceEpoch,
    'status': status,
    'drawn_at': drawnAt?.millisecondsSinceEpoch,
  };
}

class Contribution {
  const Contribution({
    required this.id,
    required this.equbId,
    required this.membershipId,
    required this.cycleNumber,
    required this.amountCents,
    required this.paidAt,
    required this.status,
    required this.note,
  });

  final int id;
  final int equbId;
  final int membershipId;
  final int cycleNumber;
  final int amountCents;
  final DateTime paidAt;
  final String status; // paid | partial
  final String? note;

  factory Contribution.fromMap(Map<String, Object?> map) => Contribution(
    id: map['id'] as int,
    equbId: map['equb_id'] as int,
    membershipId: map['equb_member_id'] as int,
    cycleNumber: map['cycle_number'] as int,
    amountCents: map['amount_cents'] as int,
    paidAt: DateTime.fromMillisecondsSinceEpoch(map['paid_at'] as int),
    status: map['status'] as String? ?? 'paid',
    note: map['note'] as String?,
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'equb_id': equbId,
    'equb_member_id': membershipId,
    'cycle_number': cycleNumber,
    'amount_cents': amountCents,
    'paid_at': paidAt.millisecondsSinceEpoch,
    'status': status,
    'note': note,
  };
}

class Payout {
  const Payout({
    required this.id,
    required this.equbId,
    required this.membershipId,
    required this.cycleNumber,
    required this.amountCents,
    required this.paidAt,
    required this.method,
    required this.note,
    this.paid = false,
  });

  final int id;
  final int equbId;
  final int membershipId;
  final int cycleNumber;
  final int amountCents;

  /// When the winner was drawn (the ledger entry date, not necessarily the
  /// hand-over date).
  final DateTime paidAt;
  final String method; // random | manual
  final String? note;

  /// Whether the organiser has handed the payout over to the winner.
  final bool paid;

  bool get isManual => method == 'manual';

  factory Payout.fromMap(Map<String, Object?> map) => Payout(
    id: map['id'] as int,
    equbId: map['equb_id'] as int,
    membershipId: map['equb_member_id'] as int,
    cycleNumber: map['cycle_number'] as int,
    amountCents: map['amount_cents'] as int,
    paidAt: DateTime.fromMillisecondsSinceEpoch(map['paid_at'] as int),
    method: map['method'] as String? ?? 'random',
    note: map['note'] as String?,
    paid: (map['paid'] as int? ?? 0) == 1,
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'equb_id': equbId,
    'equb_member_id': membershipId,
    'cycle_number': cycleNumber,
    'amount_cents': amountCents,
    'paid_at': paidAt.millisecondsSinceEpoch,
    'method': method,
    'note': note,
    'paid': paid ? 1 : 0,
  };
}

class SmsTemplate {
  const SmsTemplate({
    required this.id,
    required this.name,
    required this.kind,
    required this.body,
    required this.updatedAt,
    this.language = 'en',
  });

  final int id;
  final String name;
  final String kind; // receipt | reminder | winner | custom

  /// Kept only so older databases and backups round-trip cleanly. The app now
  /// ships one template language.
  final String language;
  final String body;
  final DateTime updatedAt;

  String get kindLabel => switch (kind) {
    'receipt' => 'Payment receipt',
    'reminder' => 'Payment reminder',
    'winner' => 'Winner notice',
    _ => 'Custom',
  };

  factory SmsTemplate.fromMap(Map<String, Object?> map) => SmsTemplate(
    id: map['id'] as int,
    name: map['name'] as String,
    kind: map['kind'] as String,
    language: map['language'] as String? ?? 'en',
    body: map['body'] as String,
    updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
  );

  Map<String, Object?> toMap({bool includeId = true}) => <String, Object?>{
    if (includeId) 'id': id,
    'name': name,
    'kind': kind,
    'language': language,
    'body': body,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  SmsTemplate copyWith({
    String? name,
    String? kind,
    String? language,
    String? body,
  }) => SmsTemplate(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    language: language ?? this.language,
    body: body ?? this.body,
    updatedAt: DateTime.now(),
  );
}

class SmsLog {
  const SmsLog({
    required this.id,
    required this.memberId,
    required this.phone,
    required this.body,
    required this.kind,
    required this.status,
    required this.error,
    required this.createdAt,
  });

  final int id;
  final int? memberId;
  final String phone;
  final String body;
  final String kind;
  final String status; // sent | opened | failed
  final String? error;
  final DateTime createdAt;

  factory SmsLog.fromMap(Map<String, Object?> map) => SmsLog(
    id: map['id'] as int,
    memberId: map['member_id'] as int?,
    phone: map['phone'] as String,
    body: map['body'] as String,
    kind: map['kind'] as String,
    status: map['status'] as String,
    error: map['error'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );
}

class ContactRecord {
  const ContactRecord({
    required this.id,
    required this.name,
    required this.phones,
  });

  final String id;
  final String name;
  final List<String> phones;

  String get primaryPhone => phones.isEmpty ? '' : phones.first;

  factory ContactRecord.fromMap(Map<Object?, Object?> map) => ContactRecord(
    id: '${map['id']}',
    name: (map['name'] as String?)?.trim().isNotEmpty == true
        ? map['name'] as String
        : 'Unnamed contact',
    phones: <String>[
      for (final Object? phone in (map['phones'] as List<Object?>? ?? const []))
        if (phone is String && phone.trim().isNotEmpty) phone,
    ],
  );
}

class SimCard {
  const SimCard({
    required this.subscriptionId,
    required this.slotIndex,
    required this.label,
    required this.number,
  });

  final int subscriptionId;
  final int slotIndex;
  final String label;
  final String number;

  factory SimCard.fromMap(Map<Object?, Object?> map) => SimCard(
    subscriptionId: map['subscriptionId'] as int? ?? -1,
    slotIndex: map['slotIndex'] as int? ?? 0,
    label: (map['label'] as String?) ?? 'SIM',
    number: (map['number'] as String?) ?? '',
  );
}

/// A person who can receive the next payout turn.
class DrawCandidate {
  const DrawCandidate({required this.membership, required this.partner});

  final Membership membership;
  final Membership? partner;

  bool get isHalf => partner != null;

  List<Membership> get winners => <Membership>[membership, ?partner];

  String get label => isHalf
      ? '${membership.memberName} + ${partner!.memberName}'
      : membership.memberName;
}

class DrawOutcome {
  const DrawOutcome({
    required this.cycleNumber,
    required this.payouts,
    required this.winners,
    required this.isManual,
  });

  final int cycleNumber;
  final List<Payout> payouts;
  final List<Membership> winners;
  final bool isManual;

  int get totalCents =>
      payouts.fold<int>(0, (int sum, Payout p) => sum + p.amountCents);
}

/// One SMS ready to send, with its recipient context.
class SmsDraft {
  const SmsDraft({
    required this.recipientName,
    required this.phone,
    required this.body,
    required this.kind,
    this.memberId,
  });

  final String recipientName;
  final String phone;
  final String body;
  final String kind;
  final int? memberId;
}
