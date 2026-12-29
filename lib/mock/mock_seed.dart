import '../features/auth/domain/user.dart';
import '../features/shipments/domain/shipment.dart';
import '../features/shipments/domain/shipment_status.dart';
import 'mock_backend.dart';

/// Demo accounts, one per role. The people and phone numbers are made up.
const demoAccounts = {
  UserRole.courier: 'courier@example.com',
  UserRole.customer: 'customer@example.com',
  UserRole.dispatcher: 'dispatcher@example.com',
};

MockBackend seededMockBackend({DateTime Function()? now}) {
  final backend = MockBackend(now: now);
  final customer = backend.addUser(
    email: demoAccounts[UserRole.customer]!,
    fullName: 'Demo Customer',
    role: UserRole.customer,
  );
  final courier = backend.addUser(
    email: demoAccounts[UserRole.courier]!,
    fullName: 'Demo Courier',
    role: UserRole.courier,
  );
  final dispatcher = backend.addUser(
    email: demoAccounts[UserRole.dispatcher]!,
    fullName: 'Demo Dispatcher',
    role: UserRole.dispatcher,
  );

  void add(
    ShipmentDraft draft, {
    required Duration age,
    List<(ShipmentStatus, Duration, String?, String?)> moves = const [],
  }) {
    final shipment = backend.addShipment(customer, draft, age: age);
    for (final (status, movedAgo, hub, note) in moves) {
      final assigning = status == ShipmentStatus.assigned;
      backend.moveShipment(
        shipment.id,
        status,
        actor: assigning ? dispatcher : courier,
        courierId: assigning ? courier.id : null,
        hubCity: hub,
        note: note,
        age: movedAgo,
      );
    }
  }

  const assigned = ShipmentStatus.assigned;
  const pickedUp = ShipmentStatus.pickedUp;
  const inTransit = ShipmentStatus.inTransit;
  const failed = ShipmentStatus.failedDelivery;
  const delivered = ShipmentStatus.delivered;
  const assignedNote = 'Assigned to courier Demo Courier.';

  add(
    const ShipmentDraft(
      originCity: 'Addis Ababa',
      destinationCity: 'Hawassa',
      recipientName: 'Sample Recipient A',
      recipientPhone: '+000 555 0101',
      packageWeightKg: 2.4,
      declaredValueUsd: 85,
      priority: ShipmentPriority.express,
      notes: 'Fragile. Keep upright.',
    ),
    age: const Duration(hours: 7),
    moves: const [
      (assigned, Duration(hours: 6, minutes: 40), 'Addis Ababa', assignedNote),
      (pickedUp, Duration(hours: 5), 'Addis Ababa', null),
      (inTransit, Duration(hours: 3), 'Mojo', 'Left the Mojo hub.'),
    ],
  );
  add(
    const ShipmentDraft(
      originCity: 'Addis Ababa',
      destinationCity: 'Adama',
      recipientName: 'Sample Recipient B',
      recipientPhone: '+000 555 0102',
      packageWeightKg: 0.8,
    ),
    age: const Duration(hours: 9),
    moves: const [(assigned, Duration(hours: 8), 'Addis Ababa', assignedNote)],
  );
  add(
    const ShipmentDraft(
      originCity: 'Dire Dawa',
      destinationCity: 'Harar',
      recipientName: 'Sample Recipient C',
      recipientPhone: '+000 555 0103',
      packageWeightKg: 12,
      declaredValueUsd: 640,
    ),
    age: const Duration(hours: 76),
    moves: const [
      (assigned, Duration(hours: 74), 'Dire Dawa', assignedNote),
      (pickedUp, Duration(hours: 70), 'Dire Dawa', null),
      (inTransit, Duration(hours: 50), 'Dire Dawa', null),
      (failed, Duration(hours: 26), 'Harar', 'Recipient could not be reached.'),
    ],
  );
  add(
    const ShipmentDraft(
      originCity: 'Bahir Dar',
      destinationCity: 'Gondar',
      recipientName: 'Sample Recipient D',
      recipientPhone: '+000 555 0104',
      packageWeightKg: 5.1,
      declaredValueUsd: 120,
    ),
    age: const Duration(hours: 60),
    moves: const [
      (assigned, Duration(hours: 58), 'Bahir Dar', assignedNote),
      (pickedUp, Duration(hours: 55), 'Bahir Dar', null),
      (inTransit, Duration(hours: 50), 'Bahir Dar', null),
      (delivered, Duration(hours: 44), 'Gondar', 'Handed to the recipient.'),
    ],
  );
  add(
    const ShipmentDraft(
      originCity: 'Addis Ababa',
      destinationCity: 'Jimma',
      recipientName: 'Sample Recipient E',
      recipientPhone: '+000 555 0105',
      packageWeightKg: 3.3,
      priority: ShipmentPriority.express,
    ),
    age: const Duration(minutes: 25),
  );
  return backend;
}
