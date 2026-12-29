import 'package:courierflow_mobile/core/database/app_database.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/shipments/data/shipment_api.dart';
import 'package:courierflow_mobile/features/shipments/data/shipment_repository.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_status.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_view.dart';
import 'package:courierflow_mobile/features/shipments/sync/shipment_store.dart';
import 'package:courierflow_mobile/features/shipments/sync/sync_engine.dart';
import 'package:drift/native.dart';

import 'harness.dart';

const sampleDraft = ShipmentDraft(
  originCity: 'Addis Ababa',
  destinationCity: 'Mekelle',
  recipientName: 'Sample Recipient',
  recipientPhone: '+000 555 0199',
  packageWeightKg: 1.5,
);

/// The offline stack: real network code, real SQL, in-memory backend.
class ShipmentsHarness {
  ShipmentsHarness({Duration firstRetry = const Duration(hours: 1)}) {
    engine = SyncEngine(
      api: ShipmentApi(network.clients.authenticated),
      store: store,
      sessions: network.sessions,
      firstRetry: firstRetry,
    );
  }

  final NetworkHarness network = NetworkHarness();
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  late final ShipmentStore store = ShipmentStore(database);
  late final SyncEngine engine;
  late ShipmentRepository repository;
  late User user;

  Future<void> signInAs(UserRole role) async {
    user = await network.signInAs(role);
    repository = ShipmentRepository(user: user, store: store, engine: engine);
    await engine.sync();
  }

  Future<List<ShipmentView>> get views => store.read(user.id);

  Future<List<PendingOperation>> get queue => store.operations(user.id);

  Future<ShipmentView> view(String id) async =>
      (await views).singleWhere((view) => view.matches(id));

  Future<ShipmentView> firstWith(ShipmentStatus status) async =>
      (await views).firstWhere((view) => view.shipment.status == status);

  Future<void> move(String id, ShipmentStatus status, {String? note}) async =>
      repository.transition(
        (await view(id)).shipment,
        TransitionRequest(status: status, note: note),
      );

  Shipment onServer(String id) =>
      network.backend.shipments.singleWhere((shipment) => shipment.id == id);

  Future<void> dispose() async {
    engine.dispose();
    await database.close();
  }
}
