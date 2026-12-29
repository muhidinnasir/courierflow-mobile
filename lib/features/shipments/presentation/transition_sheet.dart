import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../ui/theme.dart';
import '../data/shipment_api.dart';
import '../domain/shipment.dart';
import '../domain/shipment_status.dart';

/// What the button for a change says. The sheet it opens uses the same words.
String transitionLabel(ShipmentStatus from, ShipmentStatus to) => switch (to) {
  ShipmentStatus.pickedUp => 'Confirm pickup',
  ShipmentStatus.inTransit =>
    from == ShipmentStatus.failedDelivery ? 'Try delivery again' : 'Start trip',
  ShipmentStatus.delivered => 'Confirm delivery',
  ShipmentStatus.failedDelivery => 'Report failed delivery',
  ShipmentStatus.cancelled => 'Cancel shipment',
  ShipmentStatus.created || ShipmentStatus.assigned => to.label,
};

Future<void> showTransitionSheet(
  BuildContext context, {
  required Shipment shipment,
  required ShipmentStatus target,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  builder: (_) => _TransitionSheet(shipment: shipment, target: target),
);

class _TransitionSheet extends ConsumerStatefulWidget {
  const _TransitionSheet({required this.shipment, required this.target});

  final Shipment shipment;
  final ShipmentStatus target;

  @override
  ConsumerState<_TransitionSheet> createState() => _TransitionSheetState();
}

class _TransitionSheetState extends ConsumerState<_TransitionSheet> {
  final _form = GlobalKey<FormState>();
  late final _city = TextEditingController(
    text: switch (widget.target) {
      ShipmentStatus.pickedUp => widget.shipment.originCity,
      ShipmentStatus.delivered ||
      ShipmentStatus.failedDelivery => widget.shipment.destinationCity,
      _ => '',
    },
  );
  final _note = TextEditingController();
  bool _busy = false;

  /// The failed-delivery procedure asks the courier for a clear reason.
  bool get _needsReason => widget.target == ShipmentStatus.failedDelivery;

  @override
  void dispose() {
    _city.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    String? orNull(String value) => value.trim().isEmpty ? null : value.trim();
    await ref
        .read(shipmentRepositoryProvider)!
        .transition(
          widget.shipment,
          TransitionRequest(
            status: widget.target,
            hubCity: orNull(_city.text),
            note: orNull(_note.text),
          ),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final label = transitionLabel(widget.shipment.status, widget.target);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(label, style: text.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  '${widget.shipment.originCity} to '
                  '${widget.shipment.destinationCity}. '
                  'This is added to the history and cannot be undone.',
                  style: text.bodyMedium!.copyWith(
                    color: Palette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 20),
                if (widget.target != ShipmentStatus.cancelled) ...[
                  TextFormField(
                    key: const Key('transition.city'),
                    controller: _city,
                    decoration: const InputDecoration(
                      labelText: 'City or hub (optional)',
                    ),
                    textCapitalization: TextCapitalization.words,
                    maxLength: 120,
                    buildCounter: _noCounter,
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  key: const Key('transition.note'),
                  controller: _note,
                  decoration: InputDecoration(
                    labelText: _needsReason ? 'Reason' : 'Note (optional)',
                    helperText: _needsReason
                        ? 'For example: nobody at the address'
                        : null,
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 500,
                  buildCounter: _noCounter,
                  validator: (value) =>
                      _needsReason && (value ?? '').trim().isEmpty
                      ? 'Say why the parcel could not be delivered'
                      : null,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('transition.submit'),
                  onPressed: _busy ? null : _submit,
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The limits match the API and are far beyond normal use, so a counter would
/// only be noise.
Widget? _noCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) => null;
