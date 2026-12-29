import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/network/api_exception.dart';
import '../../../ui/notice.dart';
import '../../../ui/route_rail.dart';
import '../../../ui/status_label.dart';
import '../../../ui/theme.dart';
import '../../shipments/presentation/timeline.dart';
import '../data/tracking_repository.dart';
import '../domain/public_tracking.dart';

/// Public tracking. Works without an account and shows no personal data.
class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({super.key});

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  final _form = GlobalKey<FormState>();
  final _number = TextEditingController();
  bool _busy = false;
  String? _error;
  PublicTracking? _result;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ref
          .read(trackingRepositoryProvider)
          .track(TrackingRepository.normalize(_number.text)!);
      if (mounted) setState(() => _result = result);
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.code == 'SHIPMENT_NOT_FOUND'
              ? 'No parcel has this number. Check it against your receipt.'
              : error.message,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Track a parcel')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Form(
          key: _form,
          child: TextFormField(
            key: const Key('track.number'),
            controller: _number,
            decoration: const InputDecoration(
              labelText: 'Tracking number',
              helperText: 'It looks like CF-261229-0A1B2C3D',
            ),
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            onFieldSubmitted: (_) => _submit(),
            validator: (value) =>
                TrackingRepository.normalize(value ?? '') == null
                ? 'Enter the full number, such as CF-261229-0A1B2C3D'
                : null,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const Key('track.submit'),
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Looking up' : 'Track parcel'),
        ),
        const SizedBox(height: 24),
        if (_error case final error?)
          Notice(
            message: error,
            icon: Icons.error_outline,
            tone: NoticeTone.error,
          ),
        if (_result case final result?) _Result(result),
      ],
    ),
  );
}

class _Result extends StatelessWidget {
  const _Result(this.tracking);

  final PublicTracking tracking;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TearLine(),
        const SizedBox(height: 20),
        Text(
          tracking.trackingNumber,
          style: text.bodySmall!.copyWith(color: Palette.of(context).muted),
        ),
        const SizedBox(height: 6),
        RouteHeader(
          origin: tracking.originCity,
          destination: tracking.destinationCity,
          status: tracking.status,
          large: true,
        ),
        const SizedBox(height: 14),
        Semantics(liveRegion: true, child: StatusLabel(tracking.status)),
        const SizedBox(height: 24),
        Timeline(
          entries: [
            for (final milestone in tracking.milestones)
              TimelineEntry(
                status: milestone.status,
                time: milestone.occurredAt,
                place: milestone.hubCity,
              ),
          ],
        ),
      ],
    );
  }
}
