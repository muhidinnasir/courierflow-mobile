import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../domain/shipment.dart';

class CreateShipmentScreen extends ConsumerStatefulWidget {
  const CreateShipmentScreen({super.key});

  @override
  ConsumerState<CreateShipmentScreen> createState() =>
      _CreateShipmentScreenState();
}

class _CreateShipmentScreenState extends ConsumerState<CreateShipmentScreen> {
  final _form = GlobalKey<FormState>();
  final _origin = TextEditingController();
  final _destination = TextEditingController();
  final _recipient = TextEditingController();
  final _phone = TextEditingController();
  final _weight = TextEditingController();
  final _value = TextEditingController();
  final _notes = TextEditingController();
  ShipmentPriority _priority = ShipmentPriority.standard;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in [
      _origin,
      _destination,
      _recipient,
      _phone,
      _weight,
      _value,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final id = await ref
        .read(shipmentRepositoryProvider)!
        .create(
          ShipmentDraft(
            originCity: _origin.text.trim(),
            destinationCity: _destination.text.trim(),
            recipientName: _recipient.text.trim(),
            recipientPhone: _phone.text.trim(),
            packageWeightKg: _number(_weight.text)!,
            declaredValueUsd: _number(_value.text) ?? 0,
            priority: _priority,
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          ),
        );
    if (mounted) context.go(Routes.shipment(id));
  }

  /// Accepts a decimal comma as well, which many phone keyboards produce.
  static double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('New shipment')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _text(_origin, 'create.origin', 'From (city)', minimum: 2),
          _text(_destination, 'create.destination', 'To (city)', minimum: 2),
          _text(
            _recipient,
            'create.recipient',
            'Recipient name',
            minimum: 2,
            limit: 160,
          ),
          _text(
            _phone,
            'create.phone',
            'Recipient phone',
            minimum: 7,
            limit: 40,
            keyboard: TextInputType.phone,
          ),
          _text(
            _weight,
            'create.weight',
            'Weight in kg',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              final weight = _number(value);
              return weight == null || weight <= 0 || weight > 5000
                  ? 'Enter a weight between 0 and 5000 kg'
                  : null;
            },
          ),
          _text(
            _value,
            'create.value',
            'Declared value in USD (optional)',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              if (value.isEmpty) return null;
              final amount = _number(value);
              return amount == null || amount < 0 || amount > 1000000
                  ? 'Enter an amount up to 1,000,000'
                  : null;
            },
          ),
          RadioGroup<ShipmentPriority>(
            groupValue: _priority,
            onChanged: (priority) => setState(() => _priority = priority!),
            child: Column(
              children: [
                for (final priority in ShipmentPriority.values)
                  RadioListTile(
                    key: Key('create.${priority.name}'),
                    value: priority,
                    title: Text(priority.label),
                    subtitle: Text(
                      'Delivered within ${priority.sla.inHours} hours',
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _text(
            _notes,
            'create.notes',
            'Handling notes (optional)',
            limit: 1000,
            lines: 4,
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('create.submit'),
            onPressed: _busy ? null : _submit,
            child: const Text('Register shipment'),
          ),
        ],
      ),
    ),
  );

  Widget _text(
    TextEditingController controller,
    String key,
    String label, {
    int minimum = 0,
    int limit = 120,
    int lines = 1,
    TextInputType? keyboard,
    String? Function(String value)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: Key(key),
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: keyboard,
      textInputAction: lines == 1
          ? TextInputAction.next
          : TextInputAction.newline,
      textCapitalization: TextCapitalization.words,
      minLines: 1,
      maxLines: lines,
      inputFormatters: [LengthLimitingTextInputFormatter(limit)],
      validator: (value) {
        final text = (value ?? '').trim();
        if (validator != null) return validator(text);
        return text.length < minimum
            ? 'Enter at least $minimum characters'
            : null;
      },
    ),
  );
}
