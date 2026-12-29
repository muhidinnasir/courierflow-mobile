import 'dart:convert';

import '../features/shipments/domain/shipment.dart';
import '../features/shipments/domain/shipment_status.dart';

/// Answers from a few of the API's written procedures, chosen by keyword.
///
/// The real API ranks its documents by search. This stand-in only has to
/// produce the same event stream, including the refusal when nothing matches.
List<String> answerQuestion({
  required String question,
  required Iterable<Shipment> shipments,
  required DateTime now,
}) {
  final lower = question.toLowerCase();
  final frames = <String>[];
  final answer = <String>[];

  final number = RegExp(
    r'\bCF-\d{6}-[A-F0-9]{8}\b',
    caseSensitive: false,
  ).firstMatch(question)?.group(0)?.toUpperCase();
  for (final shipment in shipments) {
    if (number == null || shipment.trackingNumber != number) continue;
    final triage = _triage(shipment, now);
    frames
      ..add(
        _frame('tool_call', {
          'tool': 'get_shipment_status',
          'arguments': {'tracking_number': number},
          'result': {
            'tracking_number': number,
            'status': shipment.status.apiValue,
            'origin_city': shipment.originCity,
            'destination_city': shipment.destinationCity,
            'priority': shipment.priority.name,
          },
        }),
      )
      ..add(
        _frame('tool_call', {
          'tool': 'evaluate_shipment_risk',
          'arguments': {'shipment_id': shipment.id},
          'result': triage,
        }),
      );
    answer
      ..add(
        'Shipment $number (${shipment.originCity} -> '
        "${shipment.destinationCity}) is currently '${shipment.status.apiValue}'.",
      )
      ..add(
        'Risk triage: ${triage['risk_level']} '
        '(${(triage['reason_codes'] as List<String>).join(', ')}). '
        'Recommended action: ${triage['recommended_action']}',
      );
  }

  for (final section in _sections) {
    if (!section.keywords.any(lower.contains)) continue;
    frames.add(
      _frame('citation', {
        'citation': section.citation,
        'title': section.title,
        'section': section.section,
        'score': 0.7,
      }),
    );
    answer.add('${section.text} [source: ${section.citation}]');
  }

  final abstained = answer.isEmpty;
  final text = abstained
      ? 'I do not have enough information in the CourierFlow SOP knowledge '
            'base or shipment records to answer that question safely.'
      : answer.join('\n\n');
  for (final (index, word) in text.split(' ').indexed) {
    frames.add(_frame('token', {'text': index == 0 ? word : ' $word'}));
  }
  return frames..add(
    _frame('done', {'engine': 'grounded-rag-v1', 'abstained': abstained}),
  );
}

String _frame(String event, Map<String, dynamic> data) =>
    'event: $event\ndata: ${jsonEncode(data)}\n\n';

Map<String, dynamic> _triage(Shipment shipment, DateTime now) {
  final hours = shipment.slaDueAt.difference(now).inMinutes / 60;
  final failed = shipment.status == ShipmentStatus.failedDelivery;
  final (level, reason, action) = switch (shipment) {
    _ when shipment.status.isTerminal => (
      'none',
      'TERMINAL_STATUS',
      'No action required; shipment is in a terminal state.',
    ),
    _ when hours < 0 => (
      failed ? 'high' : 'medium',
      'SLA_BREACHED',
      'Escalate immediately to regional dispatcher and notify recipient.',
    ),
    _ when failed => (
      'high',
      'CURRENTLY_FAILED_DELIVERY',
      'Verify recipient availability and schedule a re-delivery attempt.',
    ),
    _ when shipment.status == ShipmentStatus.created => (
      'low',
      'UNASSIGNED_SHIPMENT',
      'Assign an available courier operating between '
          '${shipment.originCity} and ${shipment.destinationCity}.',
    ),
    _ when hours <= 6 => (
      'medium',
      'SLA_DUE_SOON',
      'Confirm courier ETA and prioritize final-mile routing.',
    ),
    _ => ('low', 'ON_TRACK', 'Continue standard monitoring.'),
  };
  return {
    'tracking_number': shipment.trackingNumber,
    'risk_level': level,
    'reason_codes': [reason],
    'recommended_action': action,
    'engine': 'rule-based-v1',
    'hours_to_sla': double.parse(hours.toStringAsFixed(2)),
  };
}

class _Section {
  const _Section({
    required this.citation,
    required this.title,
    required this.section,
    required this.text,
    required this.keywords,
  });

  final String citation;
  final String title;
  final String section;
  final String text;
  final List<String> keywords;
}

/// Shortened from `docs/knowledge_base/` in courierflow-api.
const _sections = [
  _Section(
    citation: 'failed_delivery_sop#required-steps',
    title: 'Standard Operating Procedure: Failed Delivery Handling',
    section: 'Required Steps',
    text:
        'Within **2 hours**, the dispatcher verifies recipient availability '
        'and confirms the delivery address by phone. For a **first failed '
        'attempt**, reschedule and transition the shipment back to '
        '`in_transit`. After **two consecutive failed attempts**, hold the '
        'parcel at the destination hub for recipient pickup or initiate '
        'return-to-sender authorization with the customer.',
    keywords: ['fail', 'attempt', 're-deliver', 'redeliver'],
  ),
  _Section(
    citation: 'sla_escalation#escalation-thresholds',
    title: 'Standard Operating Procedure: SLA Escalation',
    section: 'Escalation Thresholds',
    text:
        'When **6 hours or fewer** remain before the SLA deadline, confirm '
        "the assigned courier's ETA and prioritize final-mile routing. When "
        'the **SLA is breached**, escalate immediately to the regional hub '
        'lead, call the courier to identify the blocker, and notify the '
        'recipient with a revised delivery window.',
    keywords: ['sla', 'escalat', 'late', 'deadline', 'breach'],
  ),
  _Section(
    citation: 'high_value_fragile_sop#handling-requirements',
    title: 'Standard Operating Procedure: High-Value and Fragile Parcels',
    section: 'Handling Requirements',
    text:
        'High-value shipments (declared value over **USD 500**) require '
        'direct recipient confirmation at delivery and must never be left '
        'unattended at a gate or reception desk.',
    keywords: ['fragile', 'high-value', 'high value', 'expensive'],
  ),
  _Section(
    citation: 'courier_assignment_sop#assignment-rules',
    title:
        'Standard Operating Procedure: Unassigned Shipments and Courier '
        'Dispatch',
    section: 'Assignment Rules',
    text:
        '**Express priority** shipments should be assigned within **30 '
        'minutes** of creation. **Standard priority** shipments should be '
        'assigned within **4 hours** of creation.',
    keywords: ['assign', 'unassigned'],
  ),
];
