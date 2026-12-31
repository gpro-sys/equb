/// SMS template selection and placeholder rendering.
library;

import '../core/dates.dart';
import '../core/money.dart';
import '../data/models.dart';

/// Picks the first template for [kind]. Templates now use a single language.
SmsTemplate? pickTemplate(List<SmsTemplate> templates, String kind) {
  for (final SmsTemplate template in templates) {
    if (template.kind == kind) return template;
  }
  return null;
}

final RegExp _placeholder = RegExp(r'\{(\w+)\}');

String renderSms(String body, Map<String, String> values) {
  return body.replaceAllMapped(
    _placeholder,
    (Match match) => values[match.group(1)] ?? match.group(0)!,
  );
}

Map<String, String> smsValues({
  required EqubGroup group,
  required EqubCycle? cycle,
  required Membership membership,
  required int amountCents,
}) => <String, String>{
  'name': membership.memberName,
  'equb_name': group.name,
  'amount': formatAmount(amountCents),
  'cycle': '${cycle?.cycleNumber ?? '-'}',
  'due_date': cycle == null ? '-' : formatDate(cycle.dueDate),
  'date': formatDate(DateTime.now()),
  'frequency': group.frequency.label,
};

SmsDraft? buildDraft({
  required EqubGroup group,
  required EqubCycle? cycle,
  required Membership membership,
  required int amountCents,
  required String kind,
  required List<SmsTemplate> templates,
}) {
  final SmsTemplate? template = pickTemplate(templates, kind);
  if (template == null) return null;
  return SmsDraft(
    recipientName: membership.memberName,
    phone: membership.memberPhone,
    body: renderSms(
      template.body,
      smsValues(
        group: group,
        cycle: cycle,
        membership: membership,
        amountCents: amountCents,
      ),
    ),
    kind: kind,
    memberId: membership.memberId,
    equbId: group.id,
    equbName: group.name,
  );
}

const List<String> smsPlaceholders = <String>[
  '{name}',
  '{equb_name}',
  '{amount}',
  '{cycle}',
  '{due_date}',
  '{date}',
  '{frequency}',
];
